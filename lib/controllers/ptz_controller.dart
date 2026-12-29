import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../models/ptz_models.dart';
import '../protocol/gostream_constants.dart';
import '../protocol/ptz_transport.dart';
import '../protocol/ptz_visca_codec.dart';

/// Controller managing multi-camera LAN IP PTZ controls (Sony VISCA over IP,
/// VISCA UDP/TCP, ONVIF Profile S, HTTP CGI), Follow PVW/PGM switcher integration,
/// 12 presets per camera, proportional joystick driving, and offline simulation.
class PtzController extends ChangeNotifier {
  static const String _prefsKey = 'gostream_ptz_cameras_v1';

  final PtzTransport _transport;
  final Future<void> Function(String key, String value)? savePref;
  final Future<String?> Function(String key)? loadPref;
  final bool Function()? isSimulatorProvider;

  final List<PtzCameraProfile> cameras = <PtzCameraProfile>[];
  final Map<int, PtzCameraRuntimeState> _runtimeBySlot =
      <int, PtzCameraRuntimeState>{};
  final List<DiscoveredPtzCamera> discoveredCameras = <DiscoveredPtzCamera>[];

  int _selectedSlot = 1;
  PtzFollowMode _followMode = PtzFollowMode.manual;
  int _panSpeed = 10; // 1..24
  int _tiltSpeed = 8; // 1..20
  int _zoomSpeed = 4; // 0..7
  int _focusSpeed = 3; // 0..7
  bool _presetSaveMode = false;

  bool _isDiscovering = false;
  double _discoveryProgress = 0.0;
  String _discoveryStatus =
      'Siap memindai kamera PTZ (ONVIF / VISCA) di jaringan LAN.';

  DateTime _lastMoveSentAt = DateTime.fromMillisecondsSinceEpoch(0);
  PtzPanDirection _activePanDir = PtzPanDirection.stop;
  PtzTiltDirection _activeTiltDir = PtzTiltDirection.stop;
  int _activeZoomDir = 0; // -1 wide, 0 stop, 1 tele
  Timer? _simDriveTimer;

  PtzController({
    PtzTransport? transport,
    this.savePref,
    this.loadPref,
    this.isSimulatorProvider,
  }) : _transport = transport ?? PtzTransport() {
    _initDefaultCameras();
    _loadPersistedProfiles();
  }

  int get selectedSlot => _selectedSlot;
  PtzFollowMode get followMode => _followMode;
  int get panSpeed => _panSpeed;
  int get tiltSpeed => _tiltSpeed;
  int get zoomSpeed => _zoomSpeed;
  int get focusSpeed => _focusSpeed;
  bool get presetSaveMode => _presetSaveMode;
  bool get isDiscovering => _isDiscovering;
  double get discoveryProgress => _discoveryProgress;
  String get discoveryStatus => _discoveryStatus;
  bool get isSimulated => isSimulatorProvider?.call() ?? false;

  PtzCameraProfile get activeCamera => cameras.firstWhere(
    (PtzCameraProfile c) => c.slot == _selectedSlot,
    orElse: () => cameras.first,
  );

  PtzCameraRuntimeState runtimeFor(int slot) =>
      _runtimeBySlot.putIfAbsent(slot, PtzCameraRuntimeState.new);

  PtzCameraRuntimeState get activeRuntime => runtimeFor(_selectedSlot);

  void _initDefaultCameras() {
    cameras
      ..clear()
      ..addAll(const <PtzCameraProfile>[
        PtzCameraProfile(
          slot: 1,
          name: 'CAM 1',
          linkedSourceId: GoStreamSourceId.in1,
          host: '192.168.1.91',
          port: 52381,
          protocol: PtzProtocolType.sonyViscaIp,
          cameraAddress: 1,
          presetNames: <int, String>{1: 'Wide', 2: 'Stage L', 3: 'Close-Up'},
        ),
        PtzCameraProfile(
          slot: 2,
          name: 'CAM 2',
          linkedSourceId: GoStreamSourceId.in2,
          host: '192.168.1.92',
          port: 52381,
          protocol: PtzProtocolType.sonyViscaIp,
          cameraAddress: 1,
          presetNames: <int, String>{1: 'Wide', 2: 'Host', 3: 'Guest'},
        ),
        PtzCameraProfile(
          slot: 3,
          name: 'CAM 3',
          linkedSourceId: GoStreamSourceId.in3,
          host: '192.168.1.93',
          port: 1259,
          protocol: PtzProtocolType.viscaUdp,
          cameraAddress: 1,
          presetNames: <int, String>{1: 'Wide', 2: 'Pulpit', 3: 'Band'},
        ),
        PtzCameraProfile(
          slot: 4,
          name: 'CAM 4',
          linkedSourceId: GoStreamSourceId.in4,
          host: '192.168.1.94',
          port: 5678,
          protocol: PtzProtocolType.viscaTcp,
          cameraAddress: 1,
          presetNames: <int, String>{1: 'Wide', 2: 'Audience', 3: 'Tight'},
        ),
        PtzCameraProfile(
          slot: 5,
          name: 'CAM 5 (AUX)',
          linkedSourceId: GoStreamSourceId.aux1,
          host: '192.168.1.95',
          port: 80,
          protocol: PtzProtocolType.onvif,
          cameraAddress: 1,
        ),
        PtzCameraProfile(
          slot: 6,
          name: 'CAM 6',
          linkedSourceId: null,
          host: '192.168.1.96',
          port: 52381,
          protocol: PtzProtocolType.sonyViscaIp,
          cameraAddress: 1,
        ),
        PtzCameraProfile(
          slot: 7,
          name: 'CAM 7',
          linkedSourceId: null,
          host: '192.168.1.97',
          port: 52381,
          protocol: PtzProtocolType.sonyViscaIp,
          cameraAddress: 1,
        ),
      ]);
    for (final c in cameras) {
      _runtimeBySlot.putIfAbsent(c.slot, PtzCameraRuntimeState.new);
    }
  }

  Future<void> _loadPersistedProfiles() async {
    final loader = loadPref;
    if (loader == null) return;
    try {
      final raw = await loader(_prefsKey);
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        _followMode = PtzFollowMode.fromId(decoded['followMode']?.toString());
        _panSpeed = ((decoded['panSpeed'] as num?)?.toInt() ?? _panSpeed).clamp(
          1,
          24,
        );
        _tiltSpeed = ((decoded['tiltSpeed'] as num?)?.toInt() ?? _tiltSpeed)
            .clamp(1, 20);
        _zoomSpeed = ((decoded['zoomSpeed'] as num?)?.toInt() ?? _zoomSpeed)
            .clamp(0, 7);
        final list = decoded['cameras'];
        if (list is List && list.isNotEmpty) {
          final parsed = list
              .whereType<Map<String, dynamic>>()
              .map(PtzCameraProfile.fromJson)
              .toList();
          if (parsed.isNotEmpty) {
            cameras
              ..clear()
              ..addAll(parsed);
          }
        }
        notifyListeners();
      }
    } catch (_) {}
  }

  Future<void> _persistProfiles() async {
    final saver = savePref;
    if (saver == null) return;
    try {
      final payload = jsonEncode(<String, dynamic>{
        'followMode': _followMode.id,
        'panSpeed': _panSpeed,
        'tiltSpeed': _tiltSpeed,
        'zoomSpeed': _zoomSpeed,
        'cameras': cameras.map((PtzCameraProfile c) => c.toJson()).toList(),
      });
      await saver(_prefsKey, payload);
    } catch (_) {}
  }

  /// Called by [GoStreamController] whenever PGM or PVW source changes.
  void syncWithSwitcherBus({required int pgmSrc, required int pvwSrc}) {
    if (_followMode == PtzFollowMode.manual) return;
    final targetSrc = _followMode == PtzFollowMode.followPvw ? pvwSrc : pgmSrc;
    for (final cam in cameras) {
      if (cam.linkedSourceId == targetSrc) {
        if (_selectedSlot != cam.slot) {
          _selectedSlot = cam.slot;
          notifyListeners();
        }
        return;
      }
    }
  }

  void selectCamera(int slot) {
    if (slot == _selectedSlot) return;
    _selectedSlot = slot;
    notifyListeners();
  }

  void setFollowMode(PtzFollowMode mode, {int? pgmSrc, int? pvwSrc}) {
    _followMode = mode;
    if (pgmSrc != null && pvwSrc != null) {
      syncWithSwitcherBus(pgmSrc: pgmSrc, pvwSrc: pvwSrc);
    }
    _persistProfiles();
    notifyListeners();
  }

  void setPanSpeed(int v) {
    _panSpeed = v.clamp(1, 24);
    _persistProfiles();
    notifyListeners();
  }

  void setTiltSpeed(int v) {
    _tiltSpeed = v.clamp(1, 20);
    _persistProfiles();
    notifyListeners();
  }

  void setZoomSpeed(int v) {
    _zoomSpeed = v.clamp(0, 7);
    _persistProfiles();
    notifyListeners();
  }

  void setFocusSpeed(int v) {
    _focusSpeed = v.clamp(0, 7);
    notifyListeners();
  }

  void setPresetSaveMode(bool enabled) {
    _presetSaveMode = enabled;
    notifyListeners();
  }

  void updateCameraProfile(PtzCameraProfile updated) {
    final idx = cameras.indexWhere(
      (PtzCameraProfile c) => c.slot == updated.slot,
    );
    if (idx >= 0) {
      cameras[idx] = updated;
    } else {
      cameras.add(updated);
    }
    _persistProfiles();
    notifyListeners();
  }

  void renamePreset(int presetNumber, String label) {
    final cam = activeCamera;
    final nextNames = Map<int, String>.from(cam.presetNames);
    if (label.trim().isEmpty) {
      nextNames.remove(presetNumber);
    } else {
      nextNames[presetNumber] = label.trim();
    }
    updateCameraProfile(cam.copyWith(presetNames: nextNames));
  }

  // ---------------------------------------------------------------------------
  // Pan / Tilt / Joystick Control
  // ---------------------------------------------------------------------------

  /// Drives Pan/Tilt proportionally from a normalized 2D joystick vector
  /// (`dx`, `dy` in `-1.0..1.0`, where `+dx` = right and `+dy` = up).
  Future<void> driveJoystick(double dx, double dy) async {
    const deadZone = 0.14;
    final magX = dx.abs();
    final magY = dy.abs();
    if (magX < deadZone && magY < deadZone) {
      if (_activePanDir != PtzPanDirection.stop ||
          _activeTiltDir != PtzTiltDirection.stop) {
        await stopPanTilt();
      }
      return;
    }

    final now = DateTime.now();
    if (now.difference(_lastMoveSentAt).inMilliseconds < 70) return;
    _lastMoveSentAt = now;

    final cam = activeCamera;
    final effX = cam.invertPan ? -dx : dx;
    final effY = cam.invertTilt ? -dy : dy;

    final panDir = effX.abs() < deadZone
        ? PtzPanDirection.stop
        : (effX > 0 ? PtzPanDirection.right : PtzPanDirection.left);
    final tiltDir = effY.abs() < deadZone
        ? PtzTiltDirection.stop
        : (effY > 0 ? PtzTiltDirection.up : PtzTiltDirection.down);

    final scaledPan = math.max(1, (_panSpeed * magX.clamp(0.2, 1.0)).round());
    final scaledTilt = math.max(1, (_tiltSpeed * magY.clamp(0.2, 1.0)).round());

    await movePanTilt(
      pan: panDir,
      tilt: tiltDir,
      panSpeedOverride: scaledPan,
      tiltSpeedOverride: scaledTilt,
      rawVectorX: effX,
      rawVectorY: effY,
    );
  }

  Future<void> movePanTilt({
    required PtzPanDirection pan,
    required PtzTiltDirection tilt,
    int? panSpeedOverride,
    int? tiltSpeedOverride,
    double? rawVectorX,
    double? rawVectorY,
  }) async {
    final cam = activeCamera;
    final pSpd = (panSpeedOverride ?? _panSpeed).clamp(1, 24);
    final tSpd = (tiltSpeedOverride ?? _tiltSpeed).clamp(1, 20);

    // Apply axis inversion when called from D-Pad
    final effPan = rawVectorX != null
        ? pan
        : (cam.invertPan
              ? (pan == PtzPanDirection.left
                    ? PtzPanDirection.right
                    : (pan == PtzPanDirection.right
                          ? PtzPanDirection.left
                          : PtzPanDirection.stop))
              : pan);
    final effTilt = rawVectorY != null
        ? tilt
        : (cam.invertTilt
              ? (tilt == PtzTiltDirection.up
                    ? PtzTiltDirection.down
                    : (tilt == PtzTiltDirection.down
                          ? PtzTiltDirection.up
                          : PtzTiltDirection.stop))
              : tilt);

    _activePanDir = effPan;
    _activeTiltDir = effTilt;
    activeRuntime.activePreset = null;
    _startSimDriveIfNeeded();

    if (isSimulated) {
      _recordCommand(
        'SIM PT (${effPan.cgiName}/${effTilt.cgiName} spd $pSpd/$tSpd)',
      );
      return;
    }

    switch (cam.protocol) {
      case PtzProtocolType.sonyViscaIp:
      case PtzProtocolType.viscaUdp:
      case PtzProtocolType.viscaTcp:
        final bytes = PtzProtocolCodec.viscaPanTiltDrive(
          cameraAddress: cam.cameraAddress,
          panSpeed: pSpd,
          tiltSpeed: tSpd,
          pan: effPan,
          tilt: effTilt,
        );
        await _sendViscaAndRecord(cam, bytes);
      case PtzProtocolType.httpCgi:
        final cmd = PtzProtocolCodec.cgiMoveCommand(effPan, effTilt);
        final args = cmd == 'ptzstop'
            ? const <String>[]
            : <String>['$pSpd', '$tSpd'];
        final uri = PtzProtocolCodec.buildHttpCgiUri(
          cam,
          command: cmd,
          args: args,
        );
        await _sendCgiAndRecord(cam, uri);
      case PtzProtocolType.onvif:
        final vx =
            rawVectorX ??
            (effPan == PtzPanDirection.right
                ? pSpd / 24.0
                : (effPan == PtzPanDirection.left ? -pSpd / 24.0 : 0.0));
        final vy =
            rawVectorY ??
            (effTilt == PtzTiltDirection.up
                ? tSpd / 20.0
                : (effTilt == PtzTiltDirection.down ? -tSpd / 20.0 : 0.0));
        final xml = PtzProtocolCodec.buildOnvifContinuousMove(
          profileToken: cam.onvifProfileToken,
          panX: vx,
          tiltY: vy,
        );
        await _sendOnvifAndRecord(
          cam,
          soapAction: 'http://www.onvif.org/ver20/ptz/wsdl/ContinuousMove',
          bodyXml: xml,
        );
    }
  }

  Future<void> stopPanTilt() async {
    _activePanDir = PtzPanDirection.stop;
    _activeTiltDir = PtzTiltDirection.stop;
    _stopSimDriveIfIdle();

    final cam = activeCamera;
    if (isSimulated) {
      _recordCommand('SIM PT STOP');
      return;
    }

    switch (cam.protocol) {
      case PtzProtocolType.sonyViscaIp:
      case PtzProtocolType.viscaUdp:
      case PtzProtocolType.viscaTcp:
        await _sendViscaAndRecord(
          cam,
          PtzProtocolCodec.viscaPanTiltStop(
            cameraAddress: cam.cameraAddress,
            panSpeed: _panSpeed,
            tiltSpeed: _tiltSpeed,
          ),
        );
      case PtzProtocolType.httpCgi:
        await _sendCgiAndRecord(
          cam,
          PtzProtocolCodec.buildHttpCgiUri(cam, command: 'ptzstop'),
        );
      case PtzProtocolType.onvif:
        await _sendOnvifAndRecord(
          cam,
          soapAction: 'http://www.onvif.org/ver20/ptz/wsdl/Stop',
          bodyXml: PtzProtocolCodec.buildOnvifStop(
            profileToken: cam.onvifProfileToken,
            panTilt: true,
            zoom: false,
          ),
        );
    }
  }

  Future<void> goHome() async {
    _activePanDir = PtzPanDirection.stop;
    _activeTiltDir = PtzTiltDirection.stop;
    _stopSimDriveIfIdle();
    final rt = activeRuntime;
    rt.panPosition = 0.0;
    rt.tiltPosition = 0.0;
    rt.activePreset = null;

    final cam = activeCamera;
    if (isSimulated) {
      _recordCommand('SIM HOME');
      return;
    }

    switch (cam.protocol) {
      case PtzProtocolType.sonyViscaIp:
      case PtzProtocolType.viscaUdp:
      case PtzProtocolType.viscaTcp:
        await _sendViscaAndRecord(
          cam,
          PtzProtocolCodec.viscaHome(cameraAddress: cam.cameraAddress),
        );
      case PtzProtocolType.httpCgi:
        await _sendCgiAndRecord(
          cam,
          PtzProtocolCodec.buildHttpCgiUri(cam, command: 'home'),
        );
      case PtzProtocolType.onvif:
        await _sendOnvifAndRecord(
          cam,
          soapAction: 'http://www.onvif.org/ver20/ptz/wsdl/GotoHomePosition',
          bodyXml: PtzProtocolCodec.buildOnvifGotoHome(
            profileToken: cam.onvifProfileToken,
          ),
        );
    }
  }

  // ---------------------------------------------------------------------------
  // Zoom & Focus Control
  // ---------------------------------------------------------------------------

  Future<void> zoomTele() async {
    _activeZoomDir = 1;
    _startSimDriveIfNeeded();
    final cam = activeCamera;
    if (isSimulated) {
      _recordCommand('SIM ZOOM TELE (spd $_zoomSpeed)');
      return;
    }
    switch (cam.protocol) {
      case PtzProtocolType.sonyViscaIp:
      case PtzProtocolType.viscaUdp:
      case PtzProtocolType.viscaTcp:
        await _sendViscaAndRecord(
          cam,
          PtzProtocolCodec.viscaZoomTele(
            cameraAddress: cam.cameraAddress,
            speed: _zoomSpeed,
          ),
        );
      case PtzProtocolType.httpCgi:
        await _sendCgiAndRecord(
          cam,
          PtzProtocolCodec.buildHttpCgiUri(
            cam,
            command: 'zoomin',
            args: <String>['$_zoomSpeed'],
          ),
        );
      case PtzProtocolType.onvif:
        await _sendOnvifAndRecord(
          cam,
          soapAction: 'http://www.onvif.org/ver20/ptz/wsdl/ContinuousMove',
          bodyXml: PtzProtocolCodec.buildOnvifContinuousMove(
            profileToken: cam.onvifProfileToken,
            zoomX: (_zoomSpeed + 1) / 8.0,
          ),
        );
    }
  }

  Future<void> zoomWide() async {
    _activeZoomDir = -1;
    _startSimDriveIfNeeded();
    final cam = activeCamera;
    if (isSimulated) {
      _recordCommand('SIM ZOOM WIDE (spd $_zoomSpeed)');
      return;
    }
    switch (cam.protocol) {
      case PtzProtocolType.sonyViscaIp:
      case PtzProtocolType.viscaUdp:
      case PtzProtocolType.viscaTcp:
        await _sendViscaAndRecord(
          cam,
          PtzProtocolCodec.viscaZoomWide(
            cameraAddress: cam.cameraAddress,
            speed: _zoomSpeed,
          ),
        );
      case PtzProtocolType.httpCgi:
        await _sendCgiAndRecord(
          cam,
          PtzProtocolCodec.buildHttpCgiUri(
            cam,
            command: 'zoomout',
            args: <String>['$_zoomSpeed'],
          ),
        );
      case PtzProtocolType.onvif:
        await _sendOnvifAndRecord(
          cam,
          soapAction: 'http://www.onvif.org/ver20/ptz/wsdl/ContinuousMove',
          bodyXml: PtzProtocolCodec.buildOnvifContinuousMove(
            profileToken: cam.onvifProfileToken,
            zoomX: -(_zoomSpeed + 1) / 8.0,
          ),
        );
    }
  }

  Future<void> zoomStop() async {
    _activeZoomDir = 0;
    _stopSimDriveIfIdle();
    final cam = activeCamera;
    if (isSimulated) {
      _recordCommand('SIM ZOOM STOP');
      return;
    }
    switch (cam.protocol) {
      case PtzProtocolType.sonyViscaIp:
      case PtzProtocolType.viscaUdp:
      case PtzProtocolType.viscaTcp:
        await _sendViscaAndRecord(
          cam,
          PtzProtocolCodec.viscaZoomStop(cameraAddress: cam.cameraAddress),
        );
      case PtzProtocolType.httpCgi:
        await _sendCgiAndRecord(
          cam,
          PtzProtocolCodec.buildHttpCgiUri(cam, command: 'zoomstop'),
        );
      case PtzProtocolType.onvif:
        await _sendOnvifAndRecord(
          cam,
          soapAction: 'http://www.onvif.org/ver20/ptz/wsdl/Stop',
          bodyXml: PtzProtocolCodec.buildOnvifStop(
            profileToken: cam.onvifProfileToken,
            panTilt: false,
            zoom: true,
          ),
        );
    }
  }

  Future<void> setFocusAuto(bool auto) async {
    activeRuntime.autoFocus = auto;
    final cam = activeCamera;
    if (isSimulated) {
      _recordCommand('SIM FOCUS ${auto ? 'AUTO' : 'MANUAL'}');
      return;
    }
    if (cam.protocol == PtzProtocolType.httpCgi) {
      await _sendCgiAndRecord(
        cam,
        PtzProtocolCodec.buildHttpCgiUri(
          cam,
          command: auto ? 'focusauto' : 'focusmanual',
        ),
      );
      return;
    }
    await _sendViscaAndRecord(
      cam,
      PtzProtocolCodec.viscaFocusMode(
        cameraAddress: cam.cameraAddress,
        auto: auto,
      ),
    );
  }

  Future<void> triggerOnePushFocus() async {
    final cam = activeCamera;
    if (isSimulated) {
      _recordCommand('SIM FOCUS ONE-PUSH AF');
      return;
    }
    await _sendViscaAndRecord(
      cam,
      PtzProtocolCodec.viscaFocusOnePush(cameraAddress: cam.cameraAddress),
    );
  }

  Future<void> focusNear() async {
    activeRuntime.autoFocus = false;
    final cam = activeCamera;
    if (isSimulated) {
      _recordCommand('SIM FOCUS NEAR');
      return;
    }
    if (cam.protocol == PtzProtocolType.httpCgi) {
      await _sendCgiAndRecord(
        cam,
        PtzProtocolCodec.buildHttpCgiUri(
          cam,
          command: 'focusin',
          args: <String>['$_focusSpeed'],
        ),
      );
      return;
    }
    await _sendViscaAndRecord(
      cam,
      PtzProtocolCodec.viscaFocusNear(
        cameraAddress: cam.cameraAddress,
        speed: _focusSpeed,
      ),
    );
  }

  Future<void> focusFar() async {
    activeRuntime.autoFocus = false;
    final cam = activeCamera;
    if (isSimulated) {
      _recordCommand('SIM FOCUS FAR');
      return;
    }
    if (cam.protocol == PtzProtocolType.httpCgi) {
      await _sendCgiAndRecord(
        cam,
        PtzProtocolCodec.buildHttpCgiUri(
          cam,
          command: 'focusout',
          args: <String>['$_focusSpeed'],
        ),
      );
      return;
    }
    await _sendViscaAndRecord(
      cam,
      PtzProtocolCodec.viscaFocusFar(
        cameraAddress: cam.cameraAddress,
        speed: _focusSpeed,
      ),
    );
  }

  Future<void> focusStop() async {
    final cam = activeCamera;
    if (isSimulated) {
      _recordCommand('SIM FOCUS STOP');
      return;
    }
    if (cam.protocol == PtzProtocolType.httpCgi) {
      await _sendCgiAndRecord(
        cam,
        PtzProtocolCodec.buildHttpCgiUri(cam, command: 'focusstop'),
      );
      return;
    }
    await _sendViscaAndRecord(
      cam,
      PtzProtocolCodec.viscaFocusStop(cameraAddress: cam.cameraAddress),
    );
  }

  // ---------------------------------------------------------------------------
  // Presets (1..12)
  // ---------------------------------------------------------------------------

  Future<void> triggerPreset(int presetNumber) async {
    if (_presetSaveMode) {
      await savePreset(presetNumber);
      _presetSaveMode = false;
      notifyListeners();
    } else {
      await recallPreset(presetNumber);
    }
  }

  Future<void> recallPreset(int presetNumber) async {
    final cam = activeCamera;
    final rt = activeRuntime;
    rt.activePreset = presetNumber;

    final simPose = rt.simulatedPresets[presetNumber];
    if (simPose != null) {
      rt.panPosition = simPose.pan;
      rt.tiltPosition = simPose.tilt;
      rt.zoomPosition = simPose.zoom;
    }

    if (isSimulated) {
      _recordCommand('SIM RECALL PRESET #$presetNumber');
      return;
    }

    switch (cam.protocol) {
      case PtzProtocolType.sonyViscaIp:
      case PtzProtocolType.viscaUdp:
      case PtzProtocolType.viscaTcp:
        await _sendViscaAndRecord(
          cam,
          PtzProtocolCodec.viscaPreset(
            cameraAddress: cam.cameraAddress,
            presetNumber: presetNumber,
            mode: 0x02,
          ),
        );
      case PtzProtocolType.httpCgi:
        await _sendCgiAndRecord(
          cam,
          PtzProtocolCodec.buildHttpCgiUri(
            cam,
            command: 'poscall',
            args: <String>['$presetNumber'],
          ),
        );
      case PtzProtocolType.onvif:
        await _sendOnvifAndRecord(
          cam,
          soapAction: 'http://www.onvif.org/ver20/ptz/wsdl/GotoPreset',
          bodyXml: PtzProtocolCodec.buildOnvifGotoPreset(
            profileToken: cam.onvifProfileToken,
            presetNumber: presetNumber,
          ),
        );
    }
  }

  Future<void> savePreset(int presetNumber) async {
    final cam = activeCamera;
    final rt = activeRuntime;
    rt.activePreset = presetNumber;
    rt.simulatedPresets[presetNumber] = PtzSimulatedPose(
      pan: rt.panPosition,
      tilt: rt.tiltPosition,
      zoom: rt.zoomPosition,
    );

    if (!cam.savedPresets.contains(presetNumber)) {
      final updatedList = <int>[...cam.savedPresets, presetNumber]..sort();
      updateCameraProfile(cam.copyWith(savedPresets: updatedList));
    }

    if (isSimulated) {
      _recordCommand('SIM SAVE PRESET #$presetNumber');
      return;
    }

    switch (cam.protocol) {
      case PtzProtocolType.sonyViscaIp:
      case PtzProtocolType.viscaUdp:
      case PtzProtocolType.viscaTcp:
        await _sendViscaAndRecord(
          cam,
          PtzProtocolCodec.viscaPreset(
            cameraAddress: cam.cameraAddress,
            presetNumber: presetNumber,
            mode: 0x01,
          ),
        );
      case PtzProtocolType.httpCgi:
        await _sendCgiAndRecord(
          cam,
          PtzProtocolCodec.buildHttpCgiUri(
            cam,
            command: 'posset',
            args: <String>['$presetNumber'],
          ),
        );
      case PtzProtocolType.onvif:
        await _sendOnvifAndRecord(
          cam,
          soapAction: 'http://www.onvif.org/ver20/ptz/wsdl/SetPreset',
          bodyXml: PtzProtocolCodec.buildOnvifSetPreset(
            profileToken: cam.onvifProfileToken,
            presetNumber: presetNumber,
          ),
        );
    }
  }

  Future<void> clearPreset(int presetNumber) async {
    final cam = activeCamera;
    final rt = activeRuntime;
    rt.simulatedPresets.remove(presetNumber);
    if (rt.activePreset == presetNumber) rt.activePreset = null;
    if (cam.savedPresets.contains(presetNumber)) {
      final updatedList = cam.savedPresets
          .where((int p) => p != presetNumber)
          .toList();
      updateCameraProfile(cam.copyWith(savedPresets: updatedList));
    }
    if (isSimulated) {
      _recordCommand('SIM CLEAR PRESET #$presetNumber');
      return;
    }
    await _sendViscaAndRecord(
      cam,
      PtzProtocolCodec.viscaPreset(
        cameraAddress: cam.cameraAddress,
        presetNumber: presetNumber,
        mode: 0x00,
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Image / Exposure / WB / Camera System Quick Controls
  // ---------------------------------------------------------------------------

  Future<void> setWhiteBalance(String mode) async {
    activeRuntime.whiteBalance = mode;
    final cam = activeCamera;
    if (isSimulated) {
      _recordCommand('SIM WB: $mode');
      return;
    }
    await _sendViscaAndRecord(
      cam,
      PtzProtocolCodec.viscaWhiteBalance(
        cameraAddress: cam.cameraAddress,
        mode: mode,
      ),
    );
  }

  Future<void> triggerOnePushWhiteBalance() async {
    final cam = activeCamera;
    if (isSimulated) {
      _recordCommand('SIM WB ONE-PUSH TRIGGER');
      return;
    }
    await _sendViscaAndRecord(
      cam,
      PtzProtocolCodec.viscaWhiteBalanceOnePushTrigger(
        cameraAddress: cam.cameraAddress,
      ),
    );
  }

  Future<void> setExposureMode(String mode) async {
    activeRuntime.exposureMode = mode;
    final cam = activeCamera;
    if (isSimulated) {
      _recordCommand('SIM EXPOSURE: $mode');
      return;
    }
    await _sendViscaAndRecord(
      cam,
      PtzProtocolCodec.viscaExposureMode(
        cameraAddress: cam.cameraAddress,
        mode: mode,
      ),
    );
  }

  Future<void> setBacklight(bool enabled) async {
    activeRuntime.backlightComp = enabled;
    final cam = activeCamera;
    if (isSimulated) {
      _recordCommand('SIM BACKLIGHT: ${enabled ? 'ON' : 'OFF'}');
      return;
    }
    await _sendViscaAndRecord(
      cam,
      PtzProtocolCodec.viscaBacklight(
        cameraAddress: cam.cameraAddress,
        enabled: enabled,
      ),
    );
  }

  Future<void> setPower(bool on) async {
    activeRuntime.powerOn = on;
    final cam = activeCamera;
    if (isSimulated) {
      _recordCommand('SIM POWER: ${on ? 'ON' : 'STANDBY'}');
      return;
    }
    await _sendViscaAndRecord(
      cam,
      PtzProtocolCodec.viscaPower(cameraAddress: cam.cameraAddress, on: on),
    );
  }

  Future<void> toggleOsdMenu() async {
    activeRuntime.osdOpen = !activeRuntime.osdOpen;
    final cam = activeCamera;
    if (isSimulated) {
      _recordCommand('SIM OSD MENU TOGGLE');
      return;
    }
    await _sendViscaAndRecord(
      cam,
      PtzProtocolCodec.viscaOsdToggle(cameraAddress: cam.cameraAddress),
    );
  }

  // ---------------------------------------------------------------------------
  // LAN Discovery
  // ---------------------------------------------------------------------------

  Future<void> discoverCameras({String? subnetHint}) async {
    if (_isDiscovering) return;
    _isDiscovering = true;
    _discoveryProgress = 0.05;
    _discoveryStatus = 'Memulai pemindaian kamera PTZ di jaringan LAN...';
    notifyListeners();

    try {
      final found = await _transport.discoverCameras(
        subnetHint: subnetHint ?? activeCamera.host,
        onProgress: (double p, String msg) {
          _discoveryProgress = p;
          _discoveryStatus = msg;
          notifyListeners();
        },
      );
      discoveredCameras
        ..clear()
        ..addAll(found);
    } finally {
      _isDiscovering = false;
      notifyListeners();
    }
  }

  void applyDiscoveredCameraToActiveSlot(DiscoveredPtzCamera discovered) {
    final cam = activeCamera;
    updateCameraProfile(
      cam.copyWith(
        host: discovered.host,
        port: discovered.port,
        protocol: discovered.protocol,
        onvifPath: discovered.onvifPath ?? cam.onvifPath,
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Internal transport & simulator telemetry helpers
  // ---------------------------------------------------------------------------

  Future<void> _sendViscaAndRecord(
    PtzCameraProfile cam,
    Uint8List payload,
  ) async {
    final res = await _transport.sendVisca(cam, payload);
    _recordCommand(res.detail, error: res.error);
  }

  Future<void> _sendCgiAndRecord(PtzCameraProfile cam, Uri uri) async {
    final res = await _transport.sendHttpCgi(cam, uri);
    _recordCommand(res.detail, error: res.error);
  }

  Future<void> _sendOnvifAndRecord(
    PtzCameraProfile cam, {
    required String soapAction,
    required String bodyXml,
  }) async {
    final res = await _transport.sendOnvifSoap(
      cam,
      soapAction: soapAction,
      bodyXml: bodyXml,
    );
    _recordCommand(res.detail, error: res.error);
  }

  void _recordCommand(String summary, {String? error}) {
    final rt = activeRuntime;
    rt.lastCommandSummary = summary;
    rt.lastError = error;
    rt.lastCommandAt = DateTime.now();
    notifyListeners();
  }

  void _startSimDriveIfNeeded() {
    if (_simDriveTimer != null) return;
    _simDriveTimer = Timer.periodic(const Duration(milliseconds: 50), (_) {
      final rt = activeRuntime;
      bool changed = false;
      if (_activePanDir == PtzPanDirection.right) {
        rt.panPosition = (rt.panPosition + 0.012 * (_panSpeed / 10.0)).clamp(
          -1.0,
          1.0,
        );
        changed = true;
      } else if (_activePanDir == PtzPanDirection.left) {
        rt.panPosition = (rt.panPosition - 0.012 * (_panSpeed / 10.0)).clamp(
          -1.0,
          1.0,
        );
        changed = true;
      }
      if (_activeTiltDir == PtzTiltDirection.up) {
        rt.tiltPosition = (rt.tiltPosition + 0.012 * (_tiltSpeed / 8.0)).clamp(
          -1.0,
          1.0,
        );
        changed = true;
      } else if (_activeTiltDir == PtzTiltDirection.down) {
        rt.tiltPosition = (rt.tiltPosition - 0.012 * (_tiltSpeed / 8.0)).clamp(
          -1.0,
          1.0,
        );
        changed = true;
      }
      if (_activeZoomDir > 0) {
        rt.zoomPosition = (rt.zoomPosition + 0.015 * ((_zoomSpeed + 1) / 4.0))
            .clamp(0.0, 1.0);
        changed = true;
      } else if (_activeZoomDir < 0) {
        rt.zoomPosition = (rt.zoomPosition - 0.015 * ((_zoomSpeed + 1) / 4.0))
            .clamp(0.0, 1.0);
        changed = true;
      }
      if (changed) notifyListeners();
    });
  }

  void _stopSimDriveIfIdle() {
    if (_activePanDir == PtzPanDirection.stop &&
        _activeTiltDir == PtzTiltDirection.stop &&
        _activeZoomDir == 0) {
      _simDriveTimer?.cancel();
      _simDriveTimer = null;
    }
  }

  @override
  void dispose() {
    _simDriveTimer?.cancel();
    _transport.dispose();
    super.dispose();
  }
}
