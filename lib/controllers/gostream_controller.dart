import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../models/gostream_state.dart';
import '../protocol/gostream_constants.dart';
import '../protocol/gostream_packet.dart';
import '../protocol/gostream_transport.dart';
import 'ptz_controller.dart';

/// Master controller managing LAN TCP/UDP connectivity, full OSEE GoStream
/// protocol state synchronization, live hardware simulator, and UI updates.
class GoStreamController extends ChangeNotifier {
  final GoStreamTransport _transport;
  final GoStreamState state = GoStreamState();
  late final PtzController ptz;

  GoStreamConnectionPhase _phase = GoStreamConnectionPhase.disconnected;
  String _connectedAddress = '192.168.1.80';
  int _connectedPort = GoStreamPacketCodec.defaultTcpPort;
  String? _lastError;
  bool _isDiscovering = false;
  double _discoveryProgress = 0.0;
  String _discoveryStatus =
      'Siap memindai perangkat OSEE GoStream di jaringan yang sama.';
  bool _keepScreenOn = true;

  final List<DiscoveredGoStreamDevice> discoveredDevices =
      <DiscoveredGoStreamDevice>[];
  final List<SavedDeviceEntry> savedDevices = <SavedDeviceEntry>[];
  final List<PacketLogEntry> packetLogs = <PacketLogEntry>[];

  // Simulator / live telemetry timers
  Timer? _simTelemetryTimer;
  Timer? _autoTransitionTimer;
  final Map<int, List<GoStreamCommand>> _simMacroRecordedSteps =
      <int, List<GoStreamCommand>>{};
  final math.Random _rng = math.Random();

  StreamSubscription<List<GoStreamCommand>>? _cmdSub;
  StreamSubscription<GoStreamConnectionPhase>? _statusSub;
  StreamSubscription<String>? _errSub;
  StreamSubscription<PacketLogEntry>? _logSub;
  StreamSubscription<({List<int> pgm, List<int> pvw})>? _tallySub;

  GoStreamController({GoStreamTransport? transport})
    : _transport = transport ?? GoStreamTransport() {
    ptz = PtzController(
      savePref: _transport.savePreference,
      loadPref: _transport.loadPreference,
      isSimulatorProvider: () => isSimulator,
    );
    _bindTransportStreams();
    _loadSavedDevices();
  }

  GoStreamConnectionPhase get phase => _phase;
  bool get isConnected =>
      _phase == GoStreamConnectionPhase.connected ||
      _phase == GoStreamConnectionPhase.syncing ||
      _phase == GoStreamConnectionPhase.simulator;
  bool get isSimulator => _phase == GoStreamConnectionPhase.simulator;
  String get connectedAddress => _connectedAddress;
  int get connectedPort => _connectedPort;
  String? get lastError => _lastError;
  bool get isDiscovering => _isDiscovering;
  double get discoveryProgress => _discoveryProgress;
  String get discoveryStatus => _discoveryStatus;
  bool get keepScreenOn => _keepScreenOn;

  void _bindTransportStreams() {
    _cmdSub = _transport.commandStream.listen((List<GoStreamCommand> cmds) {
      applyIncomingCommands(cmds);
    });
    _statusSub = _transport.statusStream.listen((GoStreamConnectionPhase next) {
      if (_phase == GoStreamConnectionPhase.simulator) return;
      _phase = next;
      if (next == GoStreamConnectionPhase.connected) {
        _lastError = null;
        _performInitialSync();
      }
      notifyListeners();
    });
    _errSub = _transport.errorStream.listen((String msg) {
      if (_phase == GoStreamConnectionPhase.simulator) return;
      _lastError = msg;
      notifyListeners();
    });
    _logSub = _transport.packetLogStream.listen(_appendPacketLog);
    _tallySub = _transport.udpTallyStream.listen((
      ({List<int> pgm, List<int> pvw}) t,
    ) {
      if (t.pgm.isNotEmpty) state.tallyPgmSources = t.pgm;
      if (t.pvw.isNotEmpty) state.tallyPvwSources = t.pvw;
      notifyListeners();
    });
  }

  void _appendPacketLog(PacketLogEntry entry) {
    packetLogs.insert(0, entry);
    if (packetLogs.length > 250) {
      packetLogs.removeRange(250, packetLogs.length);
    }
    notifyListeners();
  }

  void clearPacketLogs() {
    packetLogs.clear();
    notifyListeners();
  }

  Future<void> _loadSavedDevices() async {
    final raw = await _transport.loadPreference('saved_gostream_devices');
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          savedDevices
            ..clear()
            ..addAll(
              decoded.whereType<Map<String, dynamic>>().map(
                SavedDeviceEntry.fromJson,
              ),
            );
          if (savedDevices.isNotEmpty) {
            _connectedAddress = savedDevices.first.ip;
            _connectedPort = savedDevices.first.port;
          }
        }
      } catch (_) {}
    }
    final customLabelsRaw = await _transport.loadPreference(
      'custom_umd_labels',
    );
    if (customLabelsRaw != null && customLabelsRaw.isNotEmpty) {
      try {
        final decoded = jsonDecode(customLabelsRaw);
        if (decoded is Map) {
          decoded.forEach((dynamic k, dynamic v) {
            final id = int.tryParse(k.toString());
            if (id != null) {
              state.customSourceNames[id] = v.toString();
            }
          });
        }
      } catch (_) {}
    }
    await _transport.setKeepScreenOn(_keepScreenOn);
    notifyListeners();
  }

  Future<void> _persistSavedDevices() async {
    final encoded = jsonEncode(
      savedDevices.map((SavedDeviceEntry e) => e.toJson()).toList(),
    );
    await _transport.savePreference('saved_gostream_devices', encoded);
  }

  Future<void> toggleKeepScreenOn(bool enabled) async {
    _keepScreenOn = enabled;
    await _transport.setKeepScreenOn(enabled);
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // CONNECTION, AUTO-DISCOVERY & SIMULATOR
  // ---------------------------------------------------------------------------

  Future<void> scanLocalNetwork({String? subnetHint}) async {
    if (_isDiscovering) return;
    _isDiscovering = true;
    _discoveryProgress = 0.02;
    _discoveryStatus = 'Memulai pencarian OSEE GoStream Deck di Wi-Fi/LAN...';
    discoveredDevices.clear();
    notifyListeners();

    try {
      final found = await _transport.discoverDevices(
        subnetHint: subnetHint,
        onProgress: (double p, String msg) {
          _discoveryProgress = p;
          _discoveryStatus = msg;
          notifyListeners();
        },
      );
      discoveredDevices
        ..clear()
        ..addAll(found);
    } finally {
      _isDiscovering = false;
      notifyListeners();
    }
  }

  Future<void> connectToDevice(
    String host, {
    int port = GoStreamPacketCodec.defaultTcpPort,
    String? friendlyName,
  }) async {
    _stopSimulator();
    _connectedAddress = host.trim();
    _connectedPort = port;
    _lastError = null;
    state.initComplete = false;
    notifyListeners();

    await _transport.connect(_connectedAddress, port: _connectedPort);

    if (_transport.isConnected) {
      savedDevices.removeWhere(
        (SavedDeviceEntry d) =>
            d.ip == _connectedAddress && d.port == _connectedPort,
      );
      savedDevices.insert(
        0,
        SavedDeviceEntry(
          name: friendlyName ?? state.deviceName,
          ip: _connectedAddress,
          port: _connectedPort,
          model: state.deviceModel.displayName,
        ),
      );
      if (savedDevices.length > 8) {
        savedDevices.removeRange(8, savedDevices.length);
      }
      await _persistSavedDevices();
    }
  }

  Future<void> startSimulator({
    GoStreamModelType simulatedModel = GoStreamModelType.deck,
  }) async {
    await _transport.disconnect();
    _stopSimulator();

    _phase = GoStreamConnectionPhase.simulator;
    _connectedAddress = 'SIMULATOR (${simulatedModel.displayName})';
    _connectedPort = GoStreamPacketCodec.defaultTcpPort;
    _lastError = null;

    _applyModelProfile(simulatedModel);
    state.initComplete = true;
    state.tallyPgmSources = state.computeActivePgmTally();
    state.tallyPvwSources = state.computeActivePvwTally();

    _simTelemetryTimer = Timer.periodic(const Duration(milliseconds: 250), (_) {
      _tickSimulatorTelemetry();
    });

    notifyListeners();
  }

  void _applyModelProfile(GoStreamModelType model) {
    state.deviceModel = model;
    state.deviceName = model.displayName;
    if (model == GoStreamModelType.duet8Iso) {
      state.inputSources = List<int>.from(
        GoStreamSourceId.defaultDuet8SwitcherSources,
      );
      state.multiSourceWindowCount = 4;
      state.keyCount = 2;
      state.dskCount = 2;
      state.playCount = 2;
      for (int id = 5; id <= 8; id++) {
        state.audioChannels.putIfAbsent(
          id,
          () => AudioChannelState(sourceId: id, enableMode: 0, faderDb: -3.0),
        );
        state.isoRecordChannels.putIfAbsent(id, () => false);
      }
    } else {
      state.inputSources = List<int>.from(
        GoStreamSourceId.defaultDeckSwitcherSources,
      );
      state.multiSourceWindowCount = 2;
      state.keyCount = 1;
      state.dskCount = 1;
      state.playCount = 1;
    }
  }

  void _stopSimulator() {
    _simTelemetryTimer?.cancel();
    _simTelemetryTimer = null;
    _autoTransitionTimer?.cancel();
    _autoTransitionTimer = null;
  }

  Future<void> disconnect() async {
    _stopSimulator();
    await _transport.disconnect();
    _phase = GoStreamConnectionPhase.disconnected;
    notifyListeners();
  }

  void _tickSimulatorTelemetry() {
    // Realistic live VU meters + recording/streaming/playback counters
    state.audioChannels.forEach((int srcId, AudioChannelState ch) {
      final isLiveOnAir =
          ch.enableMode == 1 ||
          (ch.enableMode == 2 &&
              (state.pgmSrc == srcId || state.tallyPgmSources.contains(srcId)));
      if (isLiveOnAir && ch.faderDb > -70 && !state.ftbActive) {
        final base = (ch.faderDb - 12.0).clamp(-48.0, -3.0);
        final jitterL = (_rng.nextDouble() * 8.0) - 4.0;
        final jitterR = (_rng.nextDouble() * 8.0) - 4.0;
        ch.meterLeftDb = (base + jitterL).clamp(-60.0, 0.0);
        ch.meterRightDb = (base + jitterR).clamp(-60.0, 0.0);
      } else {
        ch.meterLeftDb = math.max(-60.0, ch.meterLeftDb - 9.0);
        ch.meterRightDb = math.max(-60.0, ch.meterRightDb - 9.0);
      }
    });

    // Tick once every 4 ticks (1 second) for durations
    if (DateTime.now().millisecond < 260) {
      if (state.recordingStatus > 0) {
        state.recordDurationSec++;
      }
      if (state.liveMasterStatus == 1) {
        state.liveDurationSec++;
      }
    }

    for (final p in state.playbackSlots) {
      if (p.playStatus == 1) {
        p.playheadProgress += 0.008;
        if (p.playheadProgress >= 1.0) {
          if (p.repeat) {
            p.playheadProgress = 0.0;
          } else {
            p.playheadProgress = 1.0;
            p.playStatus = 0;
          }
        }
      }
    }

    // Voice Auto-Switching simulation
    if (state.autoSwitchingEnabled && !state.inTransition) {
      final micA = state.audioChannels[state.autoAudioASource];
      final micB = state.audioChannels[state.autoAudioBSource];
      final aSpeaking =
          micA != null && micA.meterLeftDb > state.autoAudioAThreshold;
      final bSpeaking =
          micB != null && micB.meterLeftDb > state.autoAudioBThreshold;
      if (aSpeaking && bSpeaking) {
        state.pgmSrc = state.autoVideoABMap;
      } else if (aSpeaking) {
        state.pgmSrc = state.autoVideoAMap;
      } else if (bSpeaking) {
        state.pgmSrc = state.autoVideoBMap;
      }
      state.tallyPgmSources = state.computeActivePgmTally();
    }

    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // FULL PROTOCOL STATE SYNC (Matches OSEE Official Companion Sync Order)
  // ---------------------------------------------------------------------------

  Future<void> requestFullSync() => _performInitialSync();

  Future<void> _performInitialSync() async {
    if (_phase == GoStreamConnectionPhase.simulator) return;
    _phase = GoStreamConnectionPhase.syncing;
    notifyListeners();

    // Step 1: Device capability handshake
    await _transport.sendCommands(const <GoStreamCommand>[
      GoStreamCommand(
        id: GoStreamActionId.buildInfo,
        type: GoStreamReqType.get,
      ),
      GoStreamCommand(id: GoStreamActionId.deviceId, type: GoStreamReqType.get),
      GoStreamCommand(
        id: GoStreamActionId.deviceName,
        type: GoStreamReqType.get,
      ),
      GoStreamCommand(
        id: GoStreamActionId.inputList,
        type: GoStreamReqType.get,
      ),
      GoStreamCommand(
        id: GoStreamActionId.fwVersion,
        type: GoStreamReqType.get,
      ),
      GoStreamCommand(
        id: GoStreamActionId.deviceType,
        type: GoStreamReqType.get,
      ),
      GoStreamCommand(
        id: GoStreamActionId.audioMixerInputSourceList,
        type: GoStreamReqType.get,
      ),
      GoStreamCommand(
        id: GoStreamActionId.multiSourceWindowCount,
        type: GoStreamReqType.get,
      ),
      GoStreamCommand(id: GoStreamActionId.keyCount, type: GoStreamReqType.get),
      GoStreamCommand(id: GoStreamActionId.dskCount, type: GoStreamReqType.get),
      GoStreamCommand(
        id: GoStreamActionId.playCount,
        type: GoStreamReqType.get,
      ),
      GoStreamCommand(
        id: GoStreamActionId.recordIsoChannelList,
        type: GoStreamReqType.get,
      ),
      GoStreamCommand(
        id: GoStreamActionId.audioOutSourceList,
        type: GoStreamReqType.get,
      ),
      GoStreamCommand(
        id: GoStreamActionId.videoOutSourceList,
        type: GoStreamReqType.get,
      ),
    ]);

    await Future<void>.delayed(const Duration(milliseconds: 300));
    if (!_transport.isConnected) return;

    // Step 2: Sync MixEffect, Audio, Keyers, SuperSource, Media, Stream, Record, Macros, IO
    final batch = <GoStreamCommand>[
      // MixEffect
      const GoStreamCommand(
        id: GoStreamActionId.pgmIndex,
        type: GoStreamReqType.get,
      ),
      const GoStreamCommand(
        id: GoStreamActionId.pvwIndex,
        type: GoStreamReqType.get,
      ),
      const GoStreamCommand(
        id: GoStreamActionId.previewTransition,
        type: GoStreamReqType.get,
      ),
      const GoStreamCommand(
        id: GoStreamActionId.transitionStatus,
        type: GoStreamReqType.get,
      ),
      const GoStreamCommand(
        id: GoStreamActionId.transitionStyle,
        type: GoStreamReqType.get,
      ),
      const GoStreamCommand(
        id: GoStreamActionId.transitionMixRate,
        type: GoStreamReqType.get,
      ),
      const GoStreamCommand(
        id: GoStreamActionId.transitionDipRate,
        type: GoStreamReqType.get,
      ),
      const GoStreamCommand(
        id: GoStreamActionId.transitionDipFillSource,
        type: GoStreamReqType.get,
      ),
      const GoStreamCommand(
        id: GoStreamActionId.transitionWipeRate,
        type: GoStreamReqType.get,
      ),
      const GoStreamCommand(
        id: GoStreamActionId.transitionWipeDirection,
        type: GoStreamReqType.get,
      ),
      const GoStreamCommand(
        id: GoStreamActionId.transitionWipeXPosition,
        type: GoStreamReqType.get,
      ),
      const GoStreamCommand(
        id: GoStreamActionId.transitionWipeYPosition,
        type: GoStreamReqType.get,
      ),
      const GoStreamCommand(
        id: GoStreamActionId.transitionWipeSymmetry,
        type: GoStreamReqType.get,
      ),
      const GoStreamCommand(
        id: GoStreamActionId.transitionWipeSoftness,
        type: GoStreamReqType.get,
      ),
      const GoStreamCommand(
        id: GoStreamActionId.transitionWipeBorder,
        type: GoStreamReqType.get,
      ),
      const GoStreamCommand(
        id: GoStreamActionId.transitionWipeFillSource,
        type: GoStreamReqType.get,
      ),
      const GoStreamCommand(
        id: GoStreamActionId.ftbRate,
        type: GoStreamReqType.get,
      ),
      const GoStreamCommand(
        id: GoStreamActionId.ftbAfv,
        type: GoStreamReqType.get,
      ),
      const GoStreamCommand(
        id: GoStreamActionId.ftbStatus,
        type: GoStreamReqType.get,
      ),

      // Audio Mixer & Auto-Switching
      const GoStreamCommand(
        id: GoStreamActionId.audioMixerSwitchType,
        type: GoStreamReqType.get,
      ),
      const GoStreamCommand(
        id: GoStreamActionId.autoSwitchingEnable,
        type: GoStreamReqType.get,
      ),
      const GoStreamCommand(
        id: GoStreamActionId.autoSwitchingVideoAMapping,
        type: GoStreamReqType.get,
      ),
      const GoStreamCommand(
        id: GoStreamActionId.autoSwitchingVideoBMapping,
        type: GoStreamReqType.get,
      ),
      const GoStreamCommand(
        id: GoStreamActionId.autoSwitchingVideoABMapping,
        type: GoStreamReqType.get,
      ),

      // Color Generators
      const GoStreamCommand(
        id: GoStreamActionId.colorHue,
        type: GoStreamReqType.get,
        value: <dynamic>[0],
      ),
      const GoStreamCommand(
        id: GoStreamActionId.colorSaturation,
        type: GoStreamReqType.get,
        value: <dynamic>[0],
      ),
      const GoStreamCommand(
        id: GoStreamActionId.colorBrightness,
        type: GoStreamReqType.get,
        value: <dynamic>[0],
      ),
      const GoStreamCommand(
        id: GoStreamActionId.colorHue,
        type: GoStreamReqType.get,
        value: <dynamic>[1],
      ),
      const GoStreamCommand(
        id: GoStreamActionId.colorSaturation,
        type: GoStreamReqType.get,
        value: <dynamic>[1],
      ),
      const GoStreamCommand(
        id: GoStreamActionId.colorBrightness,
        type: GoStreamReqType.get,
        value: <dynamic>[1],
      ),

      // MultiSource
      const GoStreamCommand(
        id: GoStreamActionId.multiSourceEnable,
        type: GoStreamReqType.get,
      ),
      const GoStreamCommand(
        id: GoStreamActionId.multiSourceControlStyle,
        type: GoStreamReqType.get,
      ),
      const GoStreamCommand(
        id: GoStreamActionId.multiSourceFillSource,
        type: GoStreamReqType.get,
      ),

      // Multiview & IO
      const GoStreamCommand(
        id: GoStreamActionId.multiViewLayout,
        type: GoStreamReqType.get,
      ),
      const GoStreamCommand(
        id: GoStreamActionId.outFormat,
        type: GoStreamReqType.get,
      ),
      const GoStreamCommand(
        id: GoStreamActionId.outFormatList,
        type: GoStreamReqType.get,
      ),

      // Macros & Media
      const GoStreamCommand(
        id: GoStreamActionId.macroInfos,
        type: GoStreamReqType.get,
      ),
      const GoStreamCommand(
        id: GoStreamActionId.mediaPlayer,
        type: GoStreamReqType.get,
        value: <dynamic>[0],
      ),
      const GoStreamCommand(
        id: GoStreamActionId.mediaPlayer,
        type: GoStreamReqType.get,
        value: <dynamic>[1],
      ),

      // Recording
      const GoStreamCommand(
        id: GoStreamActionId.recordStatus,
        type: GoStreamReqType.get,
      ),
      const GoStreamCommand(
        id: GoStreamActionId.recordFormat,
        type: GoStreamReqType.get,
      ),
      const GoStreamCommand(
        id: GoStreamActionId.recordBitrate,
        type: GoStreamReqType.get,
      ),
      const GoStreamCommand(
        id: GoStreamActionId.recordDuration,
        type: GoStreamReqType.get,
      ),
      const GoStreamCommand(
        id: GoStreamActionId.recordFree,
        type: GoStreamReqType.get,
      ),
    ];

    for (final srcId in state.audioChannels.keys) {
      batch.add(
        GoStreamCommand(
          id: GoStreamActionId.audioMixerEnable,
          type: GoStreamReqType.get,
          value: <dynamic>[srcId],
        ),
      );
      batch.add(
        GoStreamCommand(
          id: GoStreamActionId.audioMixerFader,
          type: GoStreamReqType.get,
          value: <dynamic>[srcId],
        ),
      );
      batch.add(
        GoStreamCommand(
          id: GoStreamActionId.audioMixerPanning,
          type: GoStreamReqType.get,
          value: <dynamic>[srcId],
        ),
      );
    }

    for (int k = 0; k < state.keyCount; k++) {
      batch.addAll(<GoStreamCommand>[
        GoStreamCommand(
          id: GoStreamActionId.keyEnable,
          type: GoStreamReqType.get,
          value: <dynamic>[k],
        ),
        GoStreamCommand(
          id: GoStreamActionId.keyType,
          type: GoStreamReqType.get,
          value: <dynamic>[k],
        ),
        GoStreamCommand(
          id: GoStreamActionId.keyOnAir,
          type: GoStreamReqType.get,
          value: <dynamic>[k],
        ),
        GoStreamCommand(
          id: GoStreamActionId.pipFillSource,
          type: GoStreamReqType.get,
          value: <dynamic>[k],
        ),
        GoStreamCommand(
          id: GoStreamActionId.pipSize,
          type: GoStreamReqType.get,
          value: <dynamic>[k],
        ),
        GoStreamCommand(
          id: GoStreamActionId.pipXPosition,
          type: GoStreamReqType.get,
          value: <dynamic>[k],
        ),
        GoStreamCommand(
          id: GoStreamActionId.pipYPosition,
          type: GoStreamReqType.get,
          value: <dynamic>[k],
        ),
      ]);
    }

    for (int d = 0; d < state.dskCount; d++) {
      batch.addAll(<GoStreamCommand>[
        GoStreamCommand(
          id: GoStreamActionId.dskEnable,
          type: GoStreamReqType.get,
          value: <dynamic>[d],
        ),
        GoStreamCommand(
          id: GoStreamActionId.dskOnAir,
          type: GoStreamReqType.get,
          value: <dynamic>[d],
        ),
        GoStreamCommand(
          id: GoStreamActionId.dskFillSource,
          type: GoStreamReqType.get,
          value: <dynamic>[d],
        ),
        GoStreamCommand(
          id: GoStreamActionId.dskKeySource,
          type: GoStreamReqType.get,
          value: <dynamic>[d],
        ),
      ]);
    }

    for (int s = 0; s < 3; s++) {
      batch.addAll(<GoStreamCommand>[
        GoStreamCommand(
          id: GoStreamActionId.liveStreamOutputEnable,
          type: GoStreamReqType.get,
          value: <dynamic>[s],
        ),
        GoStreamCommand(
          id: GoStreamActionId.liveStreamOutputServiceName,
          type: GoStreamReqType.get,
          value: <dynamic>[s],
        ),
        GoStreamCommand(
          id: GoStreamActionId.liveStreamOutputUrl,
          type: GoStreamReqType.get,
          value: <dynamic>[s],
        ),
        GoStreamCommand(
          id: GoStreamActionId.liveStreamOutputKey,
          type: GoStreamReqType.get,
          value: <dynamic>[s],
        ),
        GoStreamCommand(
          id: GoStreamActionId.liveStreamOutputStatus,
          type: GoStreamReqType.get,
          value: <dynamic>[s],
        ),
      ]);
    }
    batch.add(
      const GoStreamCommand(
        id: GoStreamActionId.liveStreamOutputBitrate,
        type: GoStreamReqType.get,
      ),
    );

    await _transport.sendCommands(batch);
    _phase = GoStreamConnectionPhase.connected;
    notifyListeners();
  }

  /// Sends a command to the real TCP GoStream Deck, or routes it through the
  /// full binary packet codec in Simulator mode so packet logs & CRC framing
  /// are verified identically.
  Future<void> dispatchSet(String actionId, [List<dynamic>? value]) async {
    final cmd = GoStreamCommand(
      id: actionId,
      type: GoStreamReqType.set,
      value: value,
    );

    if (_phase == GoStreamConnectionPhase.simulator) {
      // Exercise actual binary CRC16 encode -> decode roundtrip!
      final wireBytes = GoStreamPacketCodec.encodeCommand(cmd);
      _appendPacketLog(
        PacketLogEntry(
          timestamp: DateTime.now(),
          outgoing: true,
          command: cmd,
          transport: 'SIM-TCP:19010',
        ),
      );
      final decoded = GoStreamStreamDecoder().addChunk(wireBytes);
      if (state.activeRecordingMacroIndex != null &&
          actionId != GoStreamActionId.macroRecordStart &&
          actionId != GoStreamActionId.macroRecordStop) {
        _simMacroRecordedSteps
            .putIfAbsent(
              state.activeRecordingMacroIndex!,
              () => <GoStreamCommand>[],
            )
            .add(cmd);
      }
      for (final d in decoded) {
        final pushEcho = GoStreamCommand(
          id: d.id,
          type: GoStreamReqType.push,
          value: d.value,
        );
        _appendPacketLog(
          PacketLogEntry(
            timestamp: DateTime.now(),
            outgoing: false,
            command: pushEcho,
            transport: 'SIM-TCP:19010',
          ),
        );
      }
      state.tallyPgmSources = state.computeActivePgmTally();
      state.tallyPvwSources = state.computeActivePvwTally();
      notifyListeners();
      return;
    }

    await _transport.sendCommand(cmd);
  }

  Future<void> sendRawCustomCommand(
    String id,
    String reqType,
    List<dynamic>? values,
  ) async {
    final cmd = GoStreamCommand(id: id, type: reqType, value: values);
    if (_phase == GoStreamConnectionPhase.simulator) {
      _appendPacketLog(
        PacketLogEntry(
          timestamp: DateTime.now(),
          outgoing: true,
          command: cmd,
          transport: 'SIM-TCP:19010',
        ),
      );
      applyIncomingCommands(<GoStreamCommand>[cmd]);
      return;
    }
    await _transport.sendCommand(cmd);
  }

  // ---------------------------------------------------------------------------
  // INCOMING PACKET STATE REDUCER (`get` & `pus` responses from GoStream Deck)
  // ---------------------------------------------------------------------------

  void applyIncomingCommands(List<GoStreamCommand> commands) {
    for (final data in commands) {
      final v = data.value ?? const <dynamic>[];
      switch (data.id) {
        // Device
        case GoStreamActionId.buildInfo:
          if (v.isNotEmpty) state.buildInfo = v[0].toString();
          break;
        case GoStreamActionId.deviceId:
          if (v.isNotEmpty) state.deviceId = v[0].toString();
          break;
        case GoStreamActionId.deviceName:
          if (v.isNotEmpty) state.deviceName = v[0].toString();
          break;
        case GoStreamActionId.fwVersion:
          if (v.isNotEmpty) state.fwVersion = v[0].toString();
          break;
        case GoStreamActionId.deviceType:
          if (v.isNotEmpty) {
            final code = _toInt(v[0]);
            _applyModelProfile(GoStreamModelType.fromCode(code));
          }
          break;
        case GoStreamActionId.inputList:
          final parsed = _parseIntList(v);
          if (parsed.isNotEmpty) state.inputSources = parsed;
          break;
        case GoStreamActionId.audioMixerInputSourceList:
          final parsed = _parseIntList(v);
          for (final srcId in parsed) {
            state.audioChannels.putIfAbsent(
              srcId,
              () => AudioChannelState(
                sourceId: srcId,
                isMic:
                    srcId == GoStreamSourceId.mic1 ||
                    srcId == GoStreamSourceId.mic2,
                isMaster: srcId == GoStreamSourceId.pgm,
              ),
            );
          }
          break;
        case GoStreamActionId.multiSourceWindowCount:
          if (v.isNotEmpty) {
            state.multiSourceWindowCount = _toInt(v[0], fallback: 2);
          }
          break;
        case GoStreamActionId.keyCount:
          if (v.isNotEmpty) state.keyCount = _toInt(v[0], fallback: 1);
          break;
        case GoStreamActionId.dskCount:
          if (v.isNotEmpty) state.dskCount = _toInt(v[0], fallback: 1);
          break;
        case GoStreamActionId.playCount:
          if (v.isNotEmpty) state.playCount = _toInt(v[0], fallback: 1);
          break;

        // Mix / Effect
        case GoStreamActionId.pgmIndex:
          if (v.isNotEmpty) state.pgmSrc = _toInt(v[0]);
          break;
        case GoStreamActionId.pvwIndex:
          if (v.isNotEmpty) state.pvwSrc = _toInt(v[0]);
          break;
        case GoStreamActionId.transitionStatus:
          if (v.isNotEmpty) state.inTransition = _toBool(v[0]);
          break;
        case GoStreamActionId.previewTransition:
          if (v.isNotEmpty) state.prevTransition = _toBool(v[0]);
          break;
        case GoStreamActionId.transitionStyle:
          if (v.isNotEmpty) {
            final s = v[0].toString().toLowerCase();
            if (s == 'mix' || s == '0') state.transitionStyle = 0;
            if (s == 'dip' || s == '1') state.transitionStyle = 1;
            if (s == 'wipe' || s == '2') state.transitionStyle = 2;
          }
          break;
        case GoStreamActionId.transitionMixRate:
          if (v.isNotEmpty) state.mixRate = _toDouble(v[0], fallback: 1.0);
          break;
        case GoStreamActionId.transitionDipRate:
          if (v.isNotEmpty) state.dipRate = _toDouble(v[0], fallback: 1.0);
          break;
        case GoStreamActionId.transitionDipFillSource:
          if (v.isNotEmpty) state.dipFillSource = _toInt(v[0]);
          break;
        case GoStreamActionId.transitionWipeRate:
          if (v.isNotEmpty) state.wipeRate = _toDouble(v[0], fallback: 1.5);
          break;
        case GoStreamActionId.transitionWipePatternIndex:
          if (v.isNotEmpty) state.wipePatternIndex = _toInt(v[0]);
          break;
        case GoStreamActionId.transitionWipeDirection:
          if (v.isNotEmpty) state.wipeDirection = _toInt(v[0]);
          break;
        case GoStreamActionId.transitionWipeXPosition:
          if (v.isNotEmpty) state.wipeX = _toDouble(v[0]);
          break;
        case GoStreamActionId.transitionWipeYPosition:
          if (v.isNotEmpty) state.wipeY = _toDouble(v[0]);
          break;
        case GoStreamActionId.transitionWipeSymmetry:
          if (v.isNotEmpty) state.wipeSymmetry = _toDouble(v[0]);
          break;
        case GoStreamActionId.transitionWipeSoftness:
          if (v.isNotEmpty) state.wipeSoftness = _toDouble(v[0]);
          break;
        case GoStreamActionId.transitionWipeBorder:
          if (v.isNotEmpty) state.wipeBorderWidth = _toDouble(v[0]);
          break;
        case GoStreamActionId.transitionWipeFillSource:
          if (v.isNotEmpty) state.wipeFillSource = _toInt(v[0]);
          break;
        case GoStreamActionId.nextTransitionButtons:
          if (v.isNotEmpty) {
            final mask = _toInt(v[0]);
            state.nextKey1 = (mask & 1) != 0;
            state.nextDsk1 = (mask & 2) != 0;
            state.nextBkgd = (mask & 4) != 0;
          }
          break;
        case GoStreamActionId.ftbStatus:
          if (v.isNotEmpty) {
            final st = _toInt(v[0]);
            state.ftbActive = st == 1;
            state.ftbInTransition = st == 2;
          }
          break;
        case GoStreamActionId.ftbRate:
          if (v.isNotEmpty) state.ftbRate = _toDouble(v[0], fallback: 1.5);
          break;
        case GoStreamActionId.ftbAfv:
          if (v.isNotEmpty) state.ftbAfv = _toBool(v[0]);
          break;

        // USK
        case GoStreamActionId.keyEnable:
          if (v.length >= 2) {
            final u = _uskAt(_toInt(v[0]));
            u.enabled = _toBool(v[1]);
          }
          break;
        case GoStreamActionId.keyOnAir:
          if (v.length >= 2) {
            final u = _uskAt(_toInt(v[0]));
            u.onAir = _toBool(v[1]);
          } else if (v.length == 1) {
            _uskAt(0).onAir = _toBool(v[0]);
          }
          break;
        case GoStreamActionId.keyType:
          if (v.length >= 2) {
            final u = _uskAt(_toInt(v[0]));
            final t = v[1].toString().toLowerCase();
            if (t.contains('luma') || t == '0') u.keyType = 0;
            if (t.contains('chroma') || t == '1') u.keyType = 1;
            if (t.contains('pattern') || t == '2') u.keyType = 2;
            if (t.contains('pip') || t == '3') u.keyType = 3;
          }
          break;
        case GoStreamActionId.pipFillSource:
          if (v.length >= 2) _uskAt(_toInt(v[0])).pipFillSource = _toInt(v[1]);
          break;
        case GoStreamActionId.pipSize:
          if (v.length >= 2) _uskAt(_toInt(v[0])).pipSize = _toDouble(v[1]);
          break;
        case GoStreamActionId.pipXPosition:
          if (v.length >= 2) _uskAt(_toInt(v[0])).pipX = _toDouble(v[1]);
          break;
        case GoStreamActionId.pipYPosition:
          if (v.length >= 2) _uskAt(_toInt(v[0])).pipY = _toDouble(v[1]);
          break;
        case GoStreamActionId.pipBorderEnable:
          if (v.length >= 2) {
            _uskAt(_toInt(v[0])).pipBorderEnabled = _toBool(v[1]);
          }
          break;
        case GoStreamActionId.pipBorderWidth:
          if (v.length >= 2) {
            _uskAt(_toInt(v[0])).pipBorderWidth = _toDouble(v[1]);
          }
          break;
        case GoStreamActionId.chromaFillSource:
          if (v.length >= 2) {
            _uskAt(_toInt(v[0])).chromaFillSource = _toInt(v[1]);
          }
          break;
        case GoStreamActionId.chromaForeground:
          if (v.length >= 2) {
            _uskAt(_toInt(v[0])).chromaForeground = _toDouble(v[1]);
          }
          break;
        case GoStreamActionId.chromaBackground:
          if (v.length >= 2) {
            _uskAt(_toInt(v[0])).chromaBackground = _toDouble(v[1]);
          }
          break;
        case GoStreamActionId.chromaKeyEdge:
          if (v.length >= 2) {
            _uskAt(_toInt(v[0])).chromaKeyEdge = _toDouble(v[1]);
          }
          break;
        case GoStreamActionId.lumaFillSource:
          if (v.length >= 2) _uskAt(_toInt(v[0])).lumaFillSource = _toInt(v[1]);
          break;
        case GoStreamActionId.lumaKeySource:
          if (v.length >= 2) _uskAt(_toInt(v[0])).lumaKeySource = _toInt(v[1]);
          break;
        case GoStreamActionId.lumaClip:
          if (v.length >= 2) _uskAt(_toInt(v[0])).lumaClip = _toDouble(v[1]);
          break;
        case GoStreamActionId.lumaGain:
          if (v.length >= 2) _uskAt(_toInt(v[0])).lumaGain = _toDouble(v[1]);
          break;
        case GoStreamActionId.patternFillSource:
          if (v.length >= 2) {
            _uskAt(_toInt(v[0])).patternFillSource = _toInt(v[1]);
          }
          break;
        case GoStreamActionId.patternWipeIndex:
          if (v.length >= 2) {
            _uskAt(_toInt(v[0])).patternWipeIndex = _toInt(v[1]);
          }
          break;
        case GoStreamActionId.patternWipeSize:
          if (v.length >= 2) {
            _uskAt(_toInt(v[0])).patternWipeSize = _toDouble(v[1]);
          }
          break;

        // DSK
        case GoStreamActionId.dskEnable:
          if (v.length >= 2) _dskAt(_toInt(v[0])).enabled = _toBool(v[1]);
          break;
        case GoStreamActionId.dskOnAir:
          if (v.length >= 2) {
            _dskAt(_toInt(v[0])).onAir = _toBool(v[1]);
          } else if (v.length == 1) {
            _dskAt(0).onAir = _toBool(v[0]);
          }
          break;
        case GoStreamActionId.dskFillSource:
          if (v.length >= 2) _dskAt(_toInt(v[0])).fillSource = _toInt(v[1]);
          break;
        case GoStreamActionId.dskKeySource:
          if (v.length >= 2) _dskAt(_toInt(v[0])).keySource = _toInt(v[1]);
          break;
        case GoStreamActionId.dskClip:
          if (v.length >= 2) _dskAt(_toInt(v[0])).clip = _toDouble(v[1]);
          break;
        case GoStreamActionId.dskGain:
          if (v.length >= 2) _dskAt(_toInt(v[0])).gain = _toDouble(v[1]);
          break;
        case GoStreamActionId.dskPreMultipliedKey:
          if (v.length >= 2) {
            _dskAt(_toInt(v[0])).preMultipliedKey = _toBool(v[1]);
          }
          break;
        case GoStreamActionId.dskInvert:
          if (v.length >= 2) _dskAt(_toInt(v[0])).invert = _toBool(v[1]);
          break;

        // MultiSource
        case GoStreamActionId.multiSourceEnable:
          if (v.isNotEmpty) state.multiSourceEnabled = _toBool(v[0]);
          break;
        case GoStreamActionId.multiSourceControlStyle:
          if (v.isNotEmpty) state.multiSourceStyle = _toInt(v[0]);
          break;
        case GoStreamActionId.multiSourceFillSource:
          if (v.isNotEmpty) state.multiSourceFillSource = _toInt(v[0]);
          break;
        case GoStreamActionId.multiSourceWindowSource:
          if (v.length >= 2) {
            final idx = _toInt(v[0]);
            if (idx >= 0 && idx < state.multiSourceWindows.length) {
              state.multiSourceWindows[idx].sourceId = _toInt(v[1]);
            }
          }
          break;
        case GoStreamActionId.multiSourceWindowEnable:
          if (v.length >= 2) {
            final idx = _toInt(v[0]);
            if (idx >= 0 && idx < state.multiSourceWindows.length) {
              state.multiSourceWindows[idx].enabled = _toBool(v[1]);
            }
          }
          break;

        // Audio Mixer
        case GoStreamActionId.audioMixerEnable:
          if (v.length >= 2) {
            _audioAt(_toInt(v[0])).enableMode = _toInt(v[1]);
          }
          break;
        case GoStreamActionId.audioMixerFader:
          if (v.length >= 2) {
            _audioAt(_toInt(v[0])).faderDb = _toDouble(v[1]);
          }
          break;
        case GoStreamActionId.audioMixerPanning:
          if (v.length >= 2) {
            _audioAt(_toInt(v[0])).pan = _toDouble(v[1]);
          }
          break;
        case GoStreamActionId.audioMixerHpf:
        case GoStreamActionId.audioMixerHpfEnable:
          if (v.length >= 2) {
            _audioAt(_toInt(v[0])).hpfEnable = _toBool(v[1]);
          }
          break;
        case GoStreamActionId.audioMixerNoiseGate:
        case GoStreamActionId.audioMixerNoiseGateEnable:
          if (v.length >= 2) {
            _audioAt(_toInt(v[0])).noiseGateEnable = _toBool(v[1]);
          }
          break;
        case GoStreamActionId.audioMixerCompressor:
        case GoStreamActionId.audioMixerCompressorEnable:
          if (v.length >= 2) {
            _audioAt(_toInt(v[0])).compressorEnable = _toBool(v[1]);
          }
          break;
        case GoStreamActionId.audioMixerEqEnable:
          if (v.length >= 2) {
            _audioAt(_toInt(v[0])).eqEnable = _toBool(v[1]);
          }
          break;
        case GoStreamActionId.audioMixerLimiter:
        case GoStreamActionId.audioMixerLimiterEnable:
          if (v.length >= 2) {
            _audioAt(_toInt(v[0])).limiterEnable = _toBool(v[1]);
          }
          break;
        case GoStreamActionId.audioMixerDelay:
          if (v.length >= 2) {
            _audioAt(_toInt(v[0])).delayMs = _toInt(v[1]);
          }
          break;
        case GoStreamActionId.audioMixerInput:
          if (v.length >= 2) {
            _audioAt(_toInt(v[0])).micInputGainDb = _toDouble(v[1]);
          }
          break;
        case GoStreamActionId.audioMixerMicType:
          if (v.length >= 2) {
            _audioAt(_toInt(v[0])).micTypeIndex = _toInt(v[1]);
          }
          break;
        case GoStreamActionId.audioMixerSwitchType:
          if (v.isNotEmpty) state.audioSwitchFadeType = _toInt(v[0]);
          break;

        // Auto-Switching
        case GoStreamActionId.autoSwitchingEnable:
          if (v.isNotEmpty) state.autoSwitchingEnabled = _toBool(v[0]);
          break;
        case GoStreamActionId.autoSwitchingVideoAMapping:
          if (v.isNotEmpty) state.autoVideoAMap = _toInt(v[0]);
          break;
        case GoStreamActionId.autoSwitchingVideoBMapping:
          if (v.isNotEmpty) state.autoVideoBMap = _toInt(v[0]);
          break;
        case GoStreamActionId.autoSwitchingVideoABMapping:
          if (v.isNotEmpty) state.autoVideoABMap = _toInt(v[0]);
          break;

        // Media Players & Stills
        case GoStreamActionId.mediaPlayer:
          if (v.length >= 3) {
            final mpIdx = _toInt(v[0]);
            if (mpIdx >= 0 && mpIdx < state.mediaPlayers.length) {
              state.mediaPlayers[mpIdx].type = _toInt(v[1]);
              state.mediaPlayers[mpIdx].stillIndex = _toInt(v[2]);
            }
          }
          break;
        case GoStreamActionId.still:
          if (v.length >= 2) {
            final idx = _toInt(v[0]);
            if (idx >= 0 && idx < state.stillPaths.length) {
              state.stillPaths[idx] = v[1].toString();
            }
          }
          break;

        // Playback
        case GoStreamActionId.playbackModeRange:
          if (v.isNotEmpty) {
            state.playbackModes = v.map((dynamic e) => e.toString()).toList();
          }
          break;
        case GoStreamActionId.playbackMode:
          if (v.length >= 2) {
            final idx = _toInt(v[0]);
            if (idx >= 0 && idx < state.playbackSlots.length) {
              state.playbackSlots[idx].mode = v[1].toString();
            }
          }
          break;
        case GoStreamActionId.playRepeat:
          if (v.length >= 2) {
            final idx = _toInt(v[0]);
            if (idx >= 0 && idx < state.playbackSlots.length) {
              state.playbackSlots[idx].repeat = _toBool(v[1]);
            }
          }
          break;
        case GoStreamActionId.playStatus:
          if (v.length >= 2) {
            final idx = _toInt(v[0]);
            if (idx >= 0 && idx < state.playbackSlots.length) {
              state.playbackSlots[idx].playStatus = _toInt(v[1]);
            }
          }
          break;

        // Streaming
        case GoStreamActionId.liveStreamOutputEnable:
          if (v.length >= 2) {
            final idx = _toInt(v[0]);
            if (idx >= 0 && idx < state.streams.length) {
              state.streams[idx].enabled = _toBool(v[1]);
            }
          }
          break;
        case GoStreamActionId.liveStreamOutputServiceName:
          if (v.length >= 2) {
            final idx = _toInt(v[0]);
            if (idx >= 0 && idx < state.streams.length) {
              state.streams[idx].platform = v[1].toString();
            }
          }
          break;
        case GoStreamActionId.liveStreamOutputUrl:
          if (v.length >= 2) {
            final idx = _toInt(v[0]);
            if (idx >= 0 && idx < state.streams.length) {
              state.streams[idx].serverUrl = v[1].toString();
            }
          }
          break;
        case GoStreamActionId.liveStreamOutputKey:
          if (v.length >= 2) {
            final idx = _toInt(v[0]);
            if (idx >= 0 && idx < state.streams.length) {
              state.streams[idx].streamKey = v[1].toString();
            }
          }
          break;
        case GoStreamActionId.liveStreamOutputStatus:
          if (v.length >= 2) {
            final idx = _toInt(v[0]);
            if (idx >= 0 && idx < state.streams.length) {
              state.streams[idx].status = _toInt(v[1]);
              final anyOn = state.streams.any(
                (StreamChannelState s) => s.status == 1,
              );
              final anyAbn = state.streams.any(
                (StreamChannelState s) => s.status == 2,
              );
              state.liveMasterStatus = anyAbn ? 2 : (anyOn ? 1 : 0);
            }
          }
          break;
        case GoStreamActionId.liveStreamOutputBitrate:
          if (v.isNotEmpty) {
            state.liveBitrateQuality = _toInt(v[0]);
            state.initComplete = true;
          }
          break;

        // Recording
        case GoStreamActionId.recordStatus:
          if (v.isNotEmpty) state.recordingStatus = _toInt(v[0]);
          break;
        case GoStreamActionId.recordFormat:
          if (v.isNotEmpty) {
            final f = v[0].toString().toUpperCase();
            state.recordFormat = f.contains('265') || f == '1' ? 1 : 0;
          }
          break;
        case GoStreamActionId.recordBitrate:
          if (v.isNotEmpty) state.recordQuality = _toInt(v[0]);
          break;
        case GoStreamActionId.recordDuration:
          if (v.isNotEmpty) state.recordDurationSec = _toInt(v[0]);
          break;
        case GoStreamActionId.recordFree:
          if (v.length >= 2) {
            state.recordFreeSpaceGb = _toDouble(v[0]);
            state.recordFreeTimeMin = _toInt(v[1]);
          }
          break;
        case GoStreamActionId.isoRecordFree:
          if (v.length >= 2) {
            state.isoFreeSpaceGb = _toDouble(v[0]);
            state.isoFreeTimeMin = _toInt(v[1]);
          }
          break;

        // Macros
        case GoStreamActionId.macroInfos:
          if (v.length >= 3) {
            final idx = _toInt(v[0]);
            if (idx >= 0 && idx < state.macros.length) {
              state.macros[idx]
                ..used = true
                ..name = v[1].toString()
                ..description = v[2].toString();
            }
          }
          break;
        case GoStreamActionId.macroRunIndex:
          if (v.length >= 2) {
            final idx = _toInt(v[0]);
            if (idx >= 0 && idx < state.macros.length) {
              state.macros[idx].running = _toInt(v[1]) == 1;
            }
          }
          break;
        case GoStreamActionId.macroRecordIndex:
          if (v.length >= 2) {
            final idx = _toInt(v[0]);
            final rec = _toInt(v[1]) == 1;
            if (idx >= 0 && idx < state.macros.length) {
              state.macros[idx]
                ..used = true
                ..recording = rec;
              state.activeRecordingMacroIndex = rec ? idx : null;
            }
          }
          break;

        // Color Generators
        case GoStreamActionId.colorHue:
          if (v.length >= 2) {
            final idx = _toInt(v[0]);
            if (idx >= 0 && idx < state.colorGenerators.length) {
              state.colorGenerators[idx].hue = _toDouble(v[1]);
            }
          }
          break;
        case GoStreamActionId.colorSaturation:
          if (v.length >= 2) {
            final idx = _toInt(v[0]);
            if (idx >= 0 && idx < state.colorGenerators.length) {
              state.colorGenerators[idx].saturation = _toDouble(v[1]);
            }
          }
          break;
        case GoStreamActionId.colorBrightness:
          if (v.length >= 2) {
            final idx = _toInt(v[0]);
            if (idx >= 0 && idx < state.colorGenerators.length) {
              state.colorGenerators[idx].brightness = _toDouble(v[1]);
            }
          }
          break;

        // Multiview & IO
        case GoStreamActionId.multiViewLayout:
          if (v.isNotEmpty) state.multiviewLayout = _toInt(v[0]);
          break;
        case GoStreamActionId.outFormat:
          if (v.isNotEmpty) state.outFormat = v[0].toString();
          break;
        case GoStreamActionId.outFormatList:
          if (v.isNotEmpty) {
            state.outFormatRange = v.map((dynamic e) => e.toString()).toList();
          }
          break;
      }
    }

    state.tallyPgmSources = state.computeActivePgmTally();
    state.tallyPvwSources = state.computeActivePvwTally();
    notifyListeners();
  }

  // ---------------------------------------------------------------------------
  // USER ACTIONS FOR ALL 15 GOSTREAM DESKTOP MODULES
  // ---------------------------------------------------------------------------

  // --- 1. MIX / EFFECT SWITCHER ---
  Future<void> selectPgm(int sourceId) async {
    state.pgmSrc = sourceId;
    await dispatchSet(GoStreamActionId.pgmIndex, <dynamic>[sourceId]);
  }

  Future<void> selectPvw(int sourceId) async {
    state.pvwSrc = sourceId;
    await dispatchSet(GoStreamActionId.pvwIndex, <dynamic>[sourceId]);
  }

  Future<void> performCut() async {
    _swapTiedLayersOnTransition();
    await dispatchSet(GoStreamActionId.cutTransition);
  }

  Future<void> performAuto() async {
    if (state.inTransition) return;
    await dispatchSet(GoStreamActionId.autoTransition);
    if (_phase == GoStreamConnectionPhase.simulator) {
      state.inTransition = true;
      final durationSec = state.transitionStyle == 0
          ? state.mixRate
          : (state.transitionStyle == 1 ? state.dipRate : state.wipeRate);
      const steps = 20;
      final stepMs = ((durationSec * 1000) / steps).round().clamp(20, 400);
      int tick = 0;
      _autoTransitionTimer?.cancel();
      _autoTransitionTimer = Timer.periodic(Duration(milliseconds: stepMs), (
        Timer t,
      ) {
        tick++;
        state.tBarPosition = (tick / steps).clamp(0.0, 1.0);
        if (tick >= steps) {
          t.cancel();
          state.inTransition = false;
          state.tBarPosition = 0.0;
          _swapTiedLayersOnTransition();
        }
        notifyListeners();
      });
    }
  }

  void _swapTiedLayersOnTransition() {
    if (state.nextBkgd) {
      final oldPgm = state.pgmSrc;
      state.pgmSrc = state.pvwSrc;
      state.pvwSrc = oldPgm;
    }
    if (state.nextKey1) {
      state.uskSlots[0].onAir = !state.uskSlots[0].onAir;
    }
    if (state.nextDsk1) {
      state.dskSlots[0].onAir = !state.dskSlots[0].onAir;
    }
    state.tallyPgmSources = state.computeActivePgmTally();
    state.tallyPvwSources = state.computeActivePvwTally();
  }

  Future<void> setTBarPosition(double normalized) async {
    final clamped = normalized.clamp(0.0, 1.0);
    state.tBarPosition = clamped;
    state.inTransition = clamped > 0.01 && clamped < 0.99;
    final wireVal = (clamped * 10000).round();
    await dispatchSet(GoStreamActionId.tBar, <dynamic>[wireVal]);
    if (clamped >= 0.995) {
      state.inTransition = false;
      state.tBarPosition = 0.0;
      _swapTiedLayersOnTransition();
      notifyListeners();
    }
  }

  Future<void> toggleNextTransitionLayer(String layer) async {
    if (layer == 'BKGD') state.nextBkgd = !state.nextBkgd;
    if (layer == 'KEY') state.nextKey1 = !state.nextKey1;
    if (layer == 'DSK') state.nextDsk1 = !state.nextDsk1;
    if (!state.nextBkgd && !state.nextKey1 && !state.nextDsk1) {
      state.nextBkgd = true;
    }
    int mask = 0;
    if (state.nextKey1) mask |= 1;
    if (state.nextDsk1) mask |= 2;
    if (state.nextBkgd) mask |= 4;
    await dispatchSet(GoStreamActionId.nextTransitionButtons, <dynamic>[mask]);
  }

  Future<void> setTransitionStyle(int styleIndex) async {
    state.transitionStyle = styleIndex.clamp(0, 2);
    const names = <String>['Mix', 'Dip', 'Wipe'];
    await dispatchSet(GoStreamActionId.transitionStyle, <dynamic>[
      names[state.transitionStyle],
    ]);
  }

  Future<void> togglePreviewTransition() async {
    state.prevTransition = !state.prevTransition;
    await dispatchSet(GoStreamActionId.previewTransition, <dynamic>[
      state.prevTransition ? 1 : 0,
    ]);
  }

  Future<void> setTransitionRate(double seconds) async {
    final r = (seconds * 2).round() / 2.0;
    if (state.transitionStyle == 0) {
      state.mixRate = r;
      await dispatchSet(GoStreamActionId.transitionMixRate, <dynamic>[r]);
    } else if (state.transitionStyle == 1) {
      state.dipRate = r;
      await dispatchSet(GoStreamActionId.transitionDipRate, <dynamic>[r]);
    } else {
      state.wipeRate = r;
      await dispatchSet(GoStreamActionId.transitionWipeRate, <dynamic>[r]);
    }
  }

  Future<void> setDipFillSource(int sourceId) async {
    state.dipFillSource = sourceId;
    await dispatchSet(GoStreamActionId.transitionDipFillSource, <dynamic>[
      sourceId,
    ]);
  }

  Future<void> setWipeParameters({
    int? pattern,
    int? direction,
    double? x,
    double? y,
    double? symmetry,
    double? softness,
    double? border,
    int? fillSource,
  }) async {
    if (pattern != null) {
      state.wipePatternIndex = pattern;
      await dispatchSet(GoStreamActionId.transitionWipePatternIndex, <dynamic>[
        pattern,
      ]);
    }
    if (direction != null) {
      state.wipeDirection = direction;
      await dispatchSet(GoStreamActionId.transitionWipeDirection, <dynamic>[
        direction,
      ]);
    }
    if (x != null) {
      state.wipeX = x;
      await dispatchSet(GoStreamActionId.transitionWipeXPosition, <dynamic>[x]);
    }
    if (y != null) {
      state.wipeY = y;
      await dispatchSet(GoStreamActionId.transitionWipeYPosition, <dynamic>[y]);
    }
    if (symmetry != null) {
      state.wipeSymmetry = symmetry;
      await dispatchSet(GoStreamActionId.transitionWipeSymmetry, <dynamic>[
        symmetry.round(),
      ]);
    }
    if (softness != null) {
      state.wipeSoftness = softness;
      await dispatchSet(GoStreamActionId.transitionWipeSoftness, <dynamic>[
        softness.round(),
      ]);
    }
    if (border != null) {
      state.wipeBorderWidth = border;
      await dispatchSet(GoStreamActionId.transitionWipeBorder, <dynamic>[
        border.round(),
      ]);
    }
    if (fillSource != null) {
      state.wipeFillSource = fillSource;
      await dispatchSet(GoStreamActionId.transitionWipeFillSource, <dynamic>[
        fillSource,
      ]);
    }
  }

  Future<void> toggleFtb() async {
    state.ftbActive = !state.ftbActive;
    await dispatchSet(GoStreamActionId.ftb);
  }

  Future<void> setFtbConfig({double? rate, bool? afv}) async {
    if (rate != null) {
      state.ftbRate = rate;
      await dispatchSet(GoStreamActionId.ftbRate, <dynamic>[rate]);
    }
    if (afv != null) {
      state.ftbAfv = afv;
      await dispatchSet(GoStreamActionId.ftbAfv, <dynamic>[afv ? 1 : 0]);
    }
  }

  // --- 2. UPSTREAM KEYER (USK: Luma / Chroma / Pattern / PIP) ---
  Future<void> setUskOnAir(int keyIndex, bool onAir) async {
    _uskAt(keyIndex).onAir = onAir;
    await dispatchSet(GoStreamActionId.keyOnAir, <dynamic>[keyIndex, onAir]);
  }

  Future<void> setUskPreviewEnable(int keyIndex, bool enabled) async {
    _uskAt(keyIndex).enabled = enabled;
    await dispatchSet(GoStreamActionId.keyEnable, <dynamic>[keyIndex, enabled]);
  }

  Future<void> setUskType(int keyIndex, int typeIndex) async {
    final u = _uskAt(keyIndex);
    u.keyType = typeIndex.clamp(0, 3);
    const wireNames = <String>['Luma', 'Chroma', 'Pattern', 'PIP'];
    await dispatchSet(GoStreamActionId.keyType, <dynamic>[
      keyIndex,
      wireNames[u.keyType],
    ]);
  }

  Future<void> updateUskPip(
    int keyIndex, {
    int? fillSource,
    double? size,
    double? x,
    double? y,
    bool? maskEnabled,
    double? maskL,
    double? maskR,
    double? maskT,
    double? maskB,
    bool? borderEnabled,
    double? borderWidth,
    double? borderHue,
    double? borderSat,
    double? borderBright,
  }) async {
    final u = _uskAt(keyIndex);
    if (fillSource != null) {
      u.pipFillSource = fillSource;
      await dispatchSet(GoStreamActionId.pipFillSource, <dynamic>[
        keyIndex,
        fillSource,
      ]);
    }
    if (size != null) {
      u.pipSize = size;
      await dispatchSet(GoStreamActionId.pipSize, <dynamic>[
        keyIndex,
        size.round(),
      ]);
    }
    if (x != null) {
      u.pipX = double.parse(x.toStringAsFixed(1));
      await dispatchSet(GoStreamActionId.pipXPosition, <dynamic>[
        keyIndex,
        u.pipX,
      ]);
    }
    if (y != null) {
      u.pipY = double.parse(y.toStringAsFixed(1));
      await dispatchSet(GoStreamActionId.pipYPosition, <dynamic>[
        keyIndex,
        u.pipY,
      ]);
    }
    if (maskEnabled != null) {
      u.pipMask.enabled = maskEnabled;
      await dispatchSet(GoStreamActionId.pipMaskEnable, <dynamic>[
        keyIndex,
        maskEnabled ? 1 : 0,
      ]);
    }
    if (maskL != null) {
      u.pipMask.left = maskL;
      await dispatchSet(GoStreamActionId.pipMaskHStart, <dynamic>[
        keyIndex,
        maskL.round(),
      ]);
    }
    if (maskR != null) {
      u.pipMask.right = maskR;
      await dispatchSet(GoStreamActionId.pipMaskHEnd, <dynamic>[
        keyIndex,
        maskR.round(),
      ]);
    }
    if (maskT != null) {
      u.pipMask.top = maskT;
      await dispatchSet(GoStreamActionId.pipMaskVStart, <dynamic>[
        keyIndex,
        maskT.round(),
      ]);
    }
    if (maskB != null) {
      u.pipMask.bottom = maskB;
      await dispatchSet(GoStreamActionId.pipMaskVEnd, <dynamic>[
        keyIndex,
        maskB.round(),
      ]);
    }
    if (borderEnabled != null) {
      u.pipBorderEnabled = borderEnabled;
      await dispatchSet(GoStreamActionId.pipBorderEnable, <dynamic>[
        keyIndex,
        borderEnabled ? 1 : 0,
      ]);
    }
    if (borderWidth != null) {
      u.pipBorderWidth = borderWidth;
      await dispatchSet(GoStreamActionId.pipBorderWidth, <dynamic>[
        keyIndex,
        borderWidth.round(),
      ]);
    }
    if (borderHue != null) {
      u.pipBorderHue = borderHue;
      await dispatchSet(GoStreamActionId.pipBorderColorHue, <dynamic>[
        keyIndex,
        borderHue.round(),
      ]);
    }
    if (borderSat != null) {
      u.pipBorderSaturation = borderSat;
      await dispatchSet(GoStreamActionId.pipBorderColorSaturation, <dynamic>[
        keyIndex,
        borderSat.round(),
      ]);
    }
    if (borderBright != null) {
      u.pipBorderBrightness = borderBright;
      await dispatchSet(GoStreamActionId.pipBorderColorBrightness, <dynamic>[
        keyIndex,
        borderBright.round(),
      ]);
    }
  }

  Future<void> updateUskChroma(
    int keyIndex, {
    int? fillSource,
    double? foreground,
    double? background,
    double? keyEdge,
    double? smpX,
    double? smpY,
    bool? sampleEnable,
    bool? resize,
    double? size,
    double? x,
    double? y,
  }) async {
    final u = _uskAt(keyIndex);
    if (fillSource != null) {
      u.chromaFillSource = fillSource;
      await dispatchSet(GoStreamActionId.chromaFillSource, <dynamic>[
        keyIndex,
        fillSource,
      ]);
    }
    if (foreground != null) {
      u.chromaForeground = foreground;
      await dispatchSet(GoStreamActionId.chromaForeground, <dynamic>[
        keyIndex,
        foreground.round(),
      ]);
    }
    if (background != null) {
      u.chromaBackground = background;
      await dispatchSet(GoStreamActionId.chromaBackground, <dynamic>[
        keyIndex,
        background.round(),
      ]);
    }
    if (keyEdge != null) {
      u.chromaKeyEdge = keyEdge;
      await dispatchSet(GoStreamActionId.chromaKeyEdge, <dynamic>[
        keyIndex,
        keyEdge.round(),
      ]);
    }
    if (smpX != null) {
      u.chromaSmpX = smpX;
      await dispatchSet(GoStreamActionId.chromaSmpXPosition, <dynamic>[
        keyIndex,
        double.parse(smpX.toStringAsFixed(1)),
      ]);
    }
    if (smpY != null) {
      u.chromaSmpY = smpY;
      await dispatchSet(GoStreamActionId.chromaSmpYPosition, <dynamic>[
        keyIndex,
        double.parse(smpY.toStringAsFixed(1)),
      ]);
    }
    if (sampleEnable != null) {
      u.chromaSampleActive = sampleEnable;
      await dispatchSet(GoStreamActionId.chromaSample, <dynamic>[
        keyIndex,
        sampleEnable ? 1 : 0,
      ]);
    }
    if (resize != null) {
      u.chromaResize = resize;
      await dispatchSet(GoStreamActionId.chromaResize, <dynamic>[
        keyIndex,
        resize ? 1 : 0,
      ]);
    }
    if (size != null) {
      u.chromaSize = size;
      await dispatchSet(GoStreamActionId.chromaSize, <dynamic>[
        keyIndex,
        size.round(),
      ]);
    }
    if (x != null) {
      u.chromaX = x;
      await dispatchSet(GoStreamActionId.chromaXPosition, <dynamic>[
        keyIndex,
        double.parse(x.toStringAsFixed(1)),
      ]);
    }
    if (y != null) {
      u.chromaY = y;
      await dispatchSet(GoStreamActionId.chromaYPosition, <dynamic>[
        keyIndex,
        double.parse(y.toStringAsFixed(1)),
      ]);
    }
  }

  Future<void> updateUskLuma(
    int keyIndex, {
    int? fillSource,
    int? keySource,
    bool? preMultiplied,
    double? clip,
    double? gain,
    bool? invert,
    bool? resize,
    double? size,
    double? x,
    double? y,
  }) async {
    final u = _uskAt(keyIndex);
    if (fillSource != null) {
      u.lumaFillSource = fillSource;
      await dispatchSet(GoStreamActionId.lumaFillSource, <dynamic>[
        keyIndex,
        fillSource,
      ]);
    }
    if (keySource != null) {
      u.lumaKeySource = keySource;
      await dispatchSet(GoStreamActionId.lumaKeySource, <dynamic>[
        keyIndex,
        keySource,
      ]);
    }
    if (preMultiplied != null) {
      u.lumaPreMultiplied = preMultiplied;
      await dispatchSet(GoStreamActionId.lumaPreMultipliedKey, <dynamic>[
        keyIndex,
        preMultiplied ? 1 : 0,
      ]);
    }
    if (clip != null) {
      u.lumaClip = clip;
      await dispatchSet(GoStreamActionId.lumaClip, <dynamic>[
        keyIndex,
        clip.round(),
      ]);
    }
    if (gain != null) {
      u.lumaGain = gain;
      await dispatchSet(GoStreamActionId.lumaGain, <dynamic>[
        keyIndex,
        gain.round(),
      ]);
    }
    if (invert != null) {
      u.lumaInvert = invert;
      await dispatchSet(GoStreamActionId.lumaInvert, <dynamic>[
        keyIndex,
        invert ? 1 : 0,
      ]);
    }
    if (resize != null) {
      u.lumaResize = resize;
      await dispatchSet(GoStreamActionId.lumaResize, <dynamic>[
        keyIndex,
        resize ? 1 : 0,
      ]);
    }
    if (size != null) {
      u.lumaSize = size;
      await dispatchSet(GoStreamActionId.lumaSize, <dynamic>[
        keyIndex,
        size.round(),
      ]);
    }
    if (x != null) {
      u.lumaX = x;
      await dispatchSet(GoStreamActionId.lumaXPosition, <dynamic>[
        keyIndex,
        double.parse(x.toStringAsFixed(1)),
      ]);
    }
    if (y != null) {
      u.lumaY = y;
      await dispatchSet(GoStreamActionId.lumaYPosition, <dynamic>[
        keyIndex,
        double.parse(y.toStringAsFixed(1)),
      ]);
    }
  }

  Future<void> updateUskPattern(
    int keyIndex, {
    int? fillSource,
    int? wipePattern,
    double? wipeSize,
    bool? resize,
    double? size,
    double? x,
    double? y,
  }) async {
    final u = _uskAt(keyIndex);
    if (fillSource != null) {
      u.patternFillSource = fillSource;
      await dispatchSet(GoStreamActionId.patternFillSource, <dynamic>[
        keyIndex,
        fillSource,
      ]);
    }
    if (wipePattern != null) {
      u.patternWipeIndex = wipePattern;
      await dispatchSet(GoStreamActionId.patternWipeIndex, <dynamic>[
        keyIndex,
        wipePattern,
      ]);
    }
    if (wipeSize != null) {
      u.patternWipeSize = wipeSize;
      await dispatchSet(GoStreamActionId.patternWipeSize, <dynamic>[
        keyIndex,
        wipeSize.round(),
      ]);
    }
    if (resize != null) {
      u.patternResize = resize;
      await dispatchSet(GoStreamActionId.patternResize, <dynamic>[
        keyIndex,
        resize ? 1 : 0,
      ]);
    }
    if (size != null) {
      u.patternSize = size;
      await dispatchSet(GoStreamActionId.patternSize, <dynamic>[
        keyIndex,
        size.round(),
      ]);
    }
    if (x != null) {
      u.patternX = x;
      await dispatchSet(GoStreamActionId.patternXPosition, <dynamic>[
        keyIndex,
        double.parse(x.toStringAsFixed(1)),
      ]);
    }
    if (y != null) {
      u.patternY = y;
      await dispatchSet(GoStreamActionId.patternYPosition, <dynamic>[
        keyIndex,
        double.parse(y.toStringAsFixed(1)),
      ]);
    }
  }

  // --- 3. DOWNSTREAM KEYER (DSK) ---
  Future<void> updateDsk(
    int dskIndex, {
    bool? onAir,
    bool? pvwEnable,
    int? fillSource,
    int? keySource,
    bool? preMultiplied,
    double? clip,
    double? gain,
    bool? invert,
    bool? maskEnabled,
    double? maskL,
    double? maskR,
    double? maskT,
    double? maskB,
  }) async {
    final d = _dskAt(dskIndex);
    if (onAir != null) {
      d.onAir = onAir;
      await dispatchSet(GoStreamActionId.dskOnAir, <dynamic>[
        dskIndex,
        onAir ? 1 : 0,
      ]);
    }
    if (pvwEnable != null) {
      d.enabled = pvwEnable;
      await dispatchSet(GoStreamActionId.dskEnable, <dynamic>[
        dskIndex,
        pvwEnable ? 1 : 0,
      ]);
    }
    if (fillSource != null) {
      d.fillSource = fillSource;
      await dispatchSet(GoStreamActionId.dskFillSource, <dynamic>[
        dskIndex,
        fillSource,
      ]);
    }
    if (keySource != null) {
      d.keySource = keySource;
      await dispatchSet(GoStreamActionId.dskKeySource, <dynamic>[
        dskIndex,
        keySource,
      ]);
    }
    if (preMultiplied != null) {
      d.preMultipliedKey = preMultiplied;
      await dispatchSet(GoStreamActionId.dskPreMultipliedKey, <dynamic>[
        dskIndex,
        preMultiplied ? 1 : 0,
      ]);
    }
    if (clip != null) {
      d.clip = clip;
      await dispatchSet(GoStreamActionId.dskClip, <dynamic>[
        dskIndex,
        clip.round(),
      ]);
    }
    if (gain != null) {
      d.gain = gain;
      await dispatchSet(GoStreamActionId.dskGain, <dynamic>[
        dskIndex,
        gain.round(),
      ]);
    }
    if (invert != null) {
      d.invert = invert;
      await dispatchSet(GoStreamActionId.dskInvert, <dynamic>[
        dskIndex,
        invert ? 1 : 0,
      ]);
    }
    if (maskEnabled != null) {
      d.mask.enabled = maskEnabled;
      await dispatchSet(GoStreamActionId.dskMaskEnable, <dynamic>[
        dskIndex,
        maskEnabled ? 1 : 0,
      ]);
    }
    if (maskL != null) {
      d.mask.left = maskL;
      await dispatchSet(GoStreamActionId.dskMaskHStart, <dynamic>[
        dskIndex,
        maskL.round(),
      ]);
    }
    if (maskR != null) {
      d.mask.right = maskR;
      await dispatchSet(GoStreamActionId.dskMaskHEnd, <dynamic>[
        dskIndex,
        maskR.round(),
      ]);
    }
    if (maskT != null) {
      d.mask.top = maskT;
      await dispatchSet(GoStreamActionId.dskMaskVStart, <dynamic>[
        dskIndex,
        maskT.round(),
      ]);
    }
    if (maskB != null) {
      d.mask.bottom = maskB;
      await dispatchSet(GoStreamActionId.dskMaskVEnd, <dynamic>[
        dskIndex,
        maskB.round(),
      ]);
    }
  }

  // --- 4. SUPERSOURCE / MULTISOURCE ---
  Future<void> updateMultiSource({
    bool? enabled,
    int? style,
    int? fillSource,
    double? controlY,
  }) async {
    if (enabled != null) {
      state.multiSourceEnabled = enabled;
      await dispatchSet(GoStreamActionId.multiSourceEnable, <dynamic>[
        enabled ? 1 : 0,
      ]);
    }
    if (style != null) {
      state.multiSourceStyle = style;
      await dispatchSet(GoStreamActionId.multiSourceControlStyle, <dynamic>[
        style,
      ]);
    }
    if (fillSource != null) {
      state.multiSourceFillSource = fillSource;
      await dispatchSet(GoStreamActionId.multiSourceFillSource, <dynamic>[
        fillSource,
      ]);
    }
    if (controlY != null) {
      state.multiSourceControlY = controlY;
      await dispatchSet(GoStreamActionId.multiSourceControlYPosition, <dynamic>[
        double.parse(controlY.toStringAsFixed(1)),
      ]);
    }
  }

  Future<void> updateMultiSourceWindow(
    int winIndex, {
    bool? enabled,
    int? sourceId,
    double? x,
    double? y,
    double? size,
    double? cropL,
    double? cropR,
    double? cropT,
    double? cropB,
    double? borderWidth,
    double? borderHue,
  }) async {
    if (winIndex < 0 || winIndex >= state.multiSourceWindows.length) return;
    final w = state.multiSourceWindows[winIndex];
    if (enabled != null) {
      w.enabled = enabled;
      await dispatchSet(GoStreamActionId.multiSourceWindowEnable, <dynamic>[
        winIndex,
        enabled ? 1 : 0,
      ]);
    }
    if (sourceId != null) {
      w.sourceId = sourceId;
      await dispatchSet(GoStreamActionId.multiSourceWindowSource, <dynamic>[
        winIndex,
        sourceId,
      ]);
    }
    if (x != null) {
      w.xPos = x;
      await dispatchSet(GoStreamActionId.multiSourceWindowXPosition, <dynamic>[
        winIndex,
        double.parse(x.toStringAsFixed(1)),
      ]);
    }
    if (y != null) {
      w.yPos = y;
      await dispatchSet(GoStreamActionId.multiSourceWindowYPosition, <dynamic>[
        winIndex,
        double.parse(y.toStringAsFixed(1)),
      ]);
    }
    if (size != null) {
      w.size = size;
      await dispatchSet(GoStreamActionId.multiSourceWindowSize, <dynamic>[
        winIndex,
        size.round(),
      ]);
    }
    if (cropL != null) {
      w.cropLeft = cropL;
      await dispatchSet(GoStreamActionId.multiSourceWindowCropLeft, <dynamic>[
        winIndex,
        cropL.round(),
      ]);
    }
    if (cropR != null) {
      w.cropRight = cropR;
      await dispatchSet(GoStreamActionId.multiSourceWindowCropRight, <dynamic>[
        winIndex,
        cropR.round(),
      ]);
    }
    if (cropT != null) {
      w.cropTop = cropT;
      await dispatchSet(GoStreamActionId.multiSourceWindowCropTop, <dynamic>[
        winIndex,
        cropT.round(),
      ]);
    }
    if (cropB != null) {
      w.cropBottom = cropB;
      await dispatchSet(GoStreamActionId.multiSourceWindowCropBottom, <dynamic>[
        winIndex,
        cropB.round(),
      ]);
    }
    if (borderWidth != null) {
      w.borderWidth = borderWidth;
      await dispatchSet(
        GoStreamActionId.multiSourceWindowBorderWidth,
        <dynamic>[winIndex, borderWidth.round()],
      );
    }
    if (borderHue != null) {
      w.borderHue = borderHue;
      await dispatchSet(GoStreamActionId.multiSourceWindowBorderHue, <dynamic>[
        winIndex,
        borderHue.round(),
      ]);
    }
  }

  // --- 5. AUDIO MIXER & VOICE AUTO-SWITCHING ---
  Future<void> updateAudioChannel(
    int sourceId, {
    int? enableMode,
    double? faderDb,
    double? pan,
    bool? hpf,
    bool? noiseGate,
    bool? compressor,
    bool? eq,
    bool? limiter,
    int? micType,
    double? micInputGain,
    int? delayMs,
  }) async {
    final ch = _audioAt(sourceId);
    if (enableMode != null) {
      ch.enableMode = enableMode.clamp(0, 2);
      await dispatchSet(GoStreamActionId.audioMixerEnable, <dynamic>[
        sourceId,
        ch.enableMode,
      ]);
    }
    if (faderDb != null) {
      ch.faderDb = (faderDb * 2).round() / 2.0;
      await dispatchSet(GoStreamActionId.audioMixerFader, <dynamic>[
        sourceId,
        ch.faderDb,
      ]);
    }
    if (pan != null) {
      ch.pan = pan.roundToDouble();
      await dispatchSet(GoStreamActionId.audioMixerPanning, <dynamic>[
        sourceId,
        ch.pan.round(),
      ]);
    }
    if (hpf != null) {
      ch.hpfEnable = hpf;
      await dispatchSet(GoStreamActionId.audioMixerHpfEnable, <dynamic>[
        sourceId,
        hpf ? 1 : 0,
      ]);
    }
    if (noiseGate != null) {
      ch.noiseGateEnable = noiseGate;
      await dispatchSet(GoStreamActionId.audioMixerNoiseGateEnable, <dynamic>[
        sourceId,
        noiseGate ? 1 : 0,
      ]);
    }
    if (compressor != null) {
      ch.compressorEnable = compressor;
      await dispatchSet(GoStreamActionId.audioMixerCompressorEnable, <dynamic>[
        sourceId,
        compressor ? 1 : 0,
      ]);
    }
    if (eq != null) {
      ch.eqEnable = eq;
      await dispatchSet(GoStreamActionId.audioMixerEqEnable, <dynamic>[
        sourceId,
        eq ? 1 : 0,
      ]);
    }
    if (limiter != null) {
      ch.limiterEnable = limiter;
      await dispatchSet(GoStreamActionId.audioMixerLimiterEnable, <dynamic>[
        sourceId,
        limiter ? 1 : 0,
      ]);
    }
    if (micType != null) {
      ch.micTypeIndex = micType;
      await dispatchSet(GoStreamActionId.audioMixerMicType, <dynamic>[
        sourceId,
        micType,
      ]);
    }
    if (micInputGain != null) {
      ch.micInputGainDb = (micInputGain * 2).round() / 2.0;
      await dispatchSet(GoStreamActionId.audioMixerInput, <dynamic>[
        sourceId,
        ch.micInputGainDb,
      ]);
    }
    if (delayMs != null) {
      ch.delayMs = delayMs;
      await dispatchSet(GoStreamActionId.audioMixerDelay, <dynamic>[
        sourceId,
        delayMs,
      ]);
    }
  }

  Future<void> setAudioMasterConfig({
    int? fadeSwitchType,
    double? headphoneDb,
    int? headphoneSource,
  }) async {
    if (fadeSwitchType != null) {
      state.audioSwitchFadeType = fadeSwitchType;
      await dispatchSet(GoStreamActionId.audioMixerSwitchType, <dynamic>[
        fadeSwitchType,
      ]);
    }
    if (headphoneDb != null || headphoneSource != null) {
      if (headphoneDb != null) state.headphoneLevelDb = headphoneDb;
      if (headphoneSource != null) state.headphoneSource = headphoneSource;
      await dispatchSet(GoStreamActionId.audioMixerHeadphone, <dynamic>[
        GoStreamSourceId.headphone,
        state.headphoneLevelDb.round(),
        state.headphoneSource,
      ]);
    }
  }

  Future<void> updateAutoSwitching({
    bool? enabled,
    int? audioA,
    double? threshA,
    int? audioB,
    double? threshB,
    int? videoA,
    int? videoB,
    int? videoAB,
    int? period,
    int? priority,
  }) async {
    if (enabled != null) {
      state.autoSwitchingEnabled = enabled;
      await dispatchSet(GoStreamActionId.autoSwitchingEnable, <dynamic>[
        enabled ? 1 : 0,
      ]);
    }
    if (audioA != null) {
      state.autoAudioASource = audioA;
      await dispatchSet(GoStreamActionId.autoSwitchingAudioSource, <dynamic>[
        0,
        audioA,
      ]);
    }
    if (threshA != null) {
      state.autoAudioAThreshold = threshA;
      await dispatchSet(GoStreamActionId.autoSwitchingAudioThreshold, <dynamic>[
        0,
        threshA.round(),
      ]);
    }
    if (audioB != null) {
      state.autoAudioBSource = audioB;
      await dispatchSet(GoStreamActionId.autoSwitchingAudioSource, <dynamic>[
        1,
        audioB,
      ]);
    }
    if (threshB != null) {
      state.autoAudioBThreshold = threshB;
      await dispatchSet(GoStreamActionId.autoSwitchingAudioThreshold, <dynamic>[
        1,
        threshB.round(),
      ]);
    }
    if (videoA != null) {
      state.autoVideoAMap = videoA;
      await dispatchSet(GoStreamActionId.autoSwitchingVideoAMapping, <dynamic>[
        videoA,
      ]);
    }
    if (videoB != null) {
      state.autoVideoBMap = videoB;
      await dispatchSet(GoStreamActionId.autoSwitchingVideoBMapping, <dynamic>[
        videoB,
      ]);
    }
    if (videoAB != null) {
      state.autoVideoABMap = videoAB;
      await dispatchSet(GoStreamActionId.autoSwitchingVideoABMapping, <dynamic>[
        videoAB,
      ]);
    }
    if (period != null) {
      state.autoPeriod = period;
      const names = <String>['Fast', 'Normal', 'Slow'];
      await dispatchSet(
        GoStreamActionId.autoSwitchingVideoSwitchingPeriod,
        <dynamic>[names[period.clamp(0, 2)]],
      );
    }
    if (priority != null) {
      state.autoPriority = priority;
      const names = <String>['Low', 'Balance', 'High'];
      await dispatchSet(
        GoStreamActionId.autoSwitchingVideoABPriority,
        <dynamic>[names[priority.clamp(0, 2)]],
      );
    }
  }

  // --- 6. MEDIA PLAYERS, STILLS & PLAYBACK ---
  Future<void> selectMediaPlayerStill(int mpIndex, int stillSlot) async {
    if (mpIndex < 0 || mpIndex >= state.mediaPlayers.length) return;
    state.mediaPlayers[mpIndex]
      ..type = 0
      ..stillIndex = stillSlot.clamp(0, 31);
    await dispatchSet(GoStreamActionId.mediaPlayer, <dynamic>[
      mpIndex,
      'Still',
      stillSlot,
    ]);
  }

  Future<void> setMediaBrowserUrl(int mpIndex, String url) async {
    if (mpIndex < 0 || mpIndex >= state.mediaPlayers.length) return;
    state.mediaPlayers[mpIndex]
      ..type = 1
      ..browserUrl = url;
    await dispatchSet(GoStreamActionId.browser, <dynamic>[0, url]);
  }

  Future<void> updatePlayback(
    int playerIndex, {
    int? playStatus,
    String? mode,
    bool? repeat,
    bool? progressBar,
    String? fileName,
  }) async {
    if (playerIndex < 0 || playerIndex >= state.playbackSlots.length) return;
    final p = state.playbackSlots[playerIndex];
    if (playStatus != null) {
      p.playStatus = playStatus;
      await dispatchSet(GoStreamActionId.playPause, <dynamic>[
        playerIndex,
        playStatus == 1 ? 1 : 0,
      ]);
    }
    if (mode != null) {
      p.mode = mode;
      await dispatchSet(GoStreamActionId.playbackMode, <dynamic>[
        playerIndex,
        mode,
      ]);
    }
    if (repeat != null) {
      p.repeat = repeat;
      await dispatchSet(GoStreamActionId.playRepeat, <dynamic>[
        playerIndex,
        repeat ? 1 : 0,
      ]);
    }
    if (progressBar != null) {
      p.showProgressBar = progressBar;
      await dispatchSet(GoStreamActionId.playbackBar, <dynamic>[
        progressBar ? 1 : 0,
      ]);
    }
    if (fileName != null) {
      p.selectedFile = fileName;
      p.playheadProgress = 0.0;
      await dispatchSet(GoStreamActionId.playFile, <dynamic>[fileName]);
    }
  }

  // --- 7. STREAMING & RECORDING ---
  Future<void> updateStreamConfig(
    int streamIndex, {
    bool? enabled,
    String? platform,
    String? serverUrl,
    String? streamKey,
  }) async {
    if (streamIndex < 0 || streamIndex >= state.streams.length) return;
    final s = state.streams[streamIndex];
    if (enabled != null) {
      s.enabled = enabled;
      await dispatchSet(GoStreamActionId.liveStreamOutputEnable, <dynamic>[
        streamIndex,
        enabled ? 1 : 0,
      ]);
    }
    if (platform != null) {
      s.platform = platform;
      await dispatchSet(GoStreamActionId.liveStreamOutputServiceName, <dynamic>[
        streamIndex,
        platform,
      ]);
    }
    if (serverUrl != null) {
      s.serverUrl = serverUrl;
      await dispatchSet(GoStreamActionId.liveStreamOutputUrl, <dynamic>[
        streamIndex,
        serverUrl,
      ]);
    }
    if (streamKey != null) {
      s.streamKey = streamKey;
      await dispatchSet(GoStreamActionId.liveStreamOutputKey, <dynamic>[
        streamIndex,
        streamKey,
      ]);
    }
  }

  Future<void> setStreamBitrateQuality(int quality) async {
    state.liveBitrateQuality = quality.clamp(0, 3);
    await dispatchSet(GoStreamActionId.liveStreamOutputBitrate, <dynamic>[
      state.liveBitrateQuality,
    ]);
  }

  Future<void> toggleMasterLiveStream(bool goLive) async {
    state.liveMasterStatus = goLive ? 1 : 0;
    if (!goLive) state.liveDurationSec = 0;
    for (final s in state.streams) {
      s.status = (goLive && s.enabled) ? 1 : 0;
    }
    await dispatchSet(GoStreamActionId.live, <dynamic>[goLive ? 1 : 0]);
  }

  Future<void> toggleRecording({required bool start, bool iso = false}) async {
    if (start) {
      state.recordingStatus = iso ? 2 : 1;
      state.recordDurationSec = 0;
      await dispatchSet(GoStreamActionId.recordStart, <dynamic>[iso ? 1 : 0]);
    } else {
      state.recordingStatus = 0;
      await dispatchSet(GoStreamActionId.recordStop);
    }
  }

  Future<void> setRecordSettings({
    int? format,
    int? quality,
    int? isoChannelId,
    bool? isoEnabled,
  }) async {
    if (format != null) {
      state.recordFormat = format;
      await dispatchSet(GoStreamActionId.recordFormat, <dynamic>[
        format == 1 ? 'H.265' : 'H.264',
      ]);
    }
    if (quality != null) {
      state.recordQuality = quality;
      await dispatchSet(GoStreamActionId.recordBitrate, <dynamic>[quality]);
    }
    if (isoChannelId != null && isoEnabled != null) {
      state.isoRecordChannels[isoChannelId] = isoEnabled;
      await dispatchSet(GoStreamActionId.recordIsoChannel, <dynamic>[
        isoChannelId,
        isoEnabled ? 1 : 0,
      ]);
    }
  }

  // --- 8. MACROS (1..100) ---
  Future<void> runMacro(int macroIndex) async {
    if (macroIndex < 0 || macroIndex >= state.macros.length) return;
    for (final m in state.macros) {
      m.running = false;
    }
    state.macros[macroIndex].running = true;
    await dispatchSet(GoStreamActionId.macroRunStart, <dynamic>[macroIndex]);

    if (_phase == GoStreamConnectionPhase.simulator) {
      final recorded = _simMacroRecordedSteps[macroIndex];
      if (recorded != null && recorded.isNotEmpty) {
        for (final step in recorded) {
          applyIncomingCommands(<GoStreamCommand>[step]);
        }
      } else if (macroIndex == 1) {
        await updateMultiSource(enabled: true);
        await selectPgm(GoStreamSourceId.multiSource);
      } else if (macroIndex == 2) {
        await updateDsk(0, onAir: true);
      } else if (macroIndex == 3) {
        await setUskType(0, 3);
        await setUskOnAir(0, true);
      }
      Future<void>.delayed(const Duration(milliseconds: 900), () {
        state.macros[macroIndex].running = false;
        notifyListeners();
      });
    }
  }

  Future<void> stopMacroRun() async {
    for (final m in state.macros) {
      m.running = false;
    }
    await dispatchSet(GoStreamActionId.macroRunStop);
  }

  Future<void> startMacroRecord(
    int macroIndex,
    String name,
    String description,
  ) async {
    if (macroIndex < 0 || macroIndex >= state.macros.length) return;
    state.activeRecordingMacroIndex = macroIndex;
    _simMacroRecordedSteps[macroIndex] = <GoStreamCommand>[];
    state.macros[macroIndex]
      ..used = true
      ..recording = true
      ..name = name.trim().isEmpty ? 'Macro ${macroIndex + 1}' : name.trim()
      ..description = description.trim();
    await dispatchSet(GoStreamActionId.macroRecordStart, <dynamic>[
      macroIndex,
      state.macros[macroIndex].name,
      state.macros[macroIndex].description,
    ]);
  }

  Future<void> addMacroSleep(int sleepMs) async {
    await dispatchSet(GoStreamActionId.macroAddSleep, <dynamic>[
      sleepMs.clamp(50, 10000),
    ]);
  }

  Future<void> stopMacroRecord() async {
    final idx = state.activeRecordingMacroIndex;
    if (idx != null && idx >= 0 && idx < state.macros.length) {
      state.macros[idx].recording = false;
    }
    state.activeRecordingMacroIndex = null;
    await dispatchSet(GoStreamActionId.macroRecordStop);
  }

  Future<void> updateMacroInfo(
    int macroIndex,
    String name,
    String description,
  ) async {
    if (macroIndex < 0 || macroIndex >= state.macros.length) return;
    state.macros[macroIndex]
      ..used = true
      ..name = name
      ..description = description;
    await dispatchSet(GoStreamActionId.macroInfo, <dynamic>[
      macroIndex,
      name,
      description,
    ]);
  }

  Future<void> deleteMacro(int macroIndex) async {
    if (macroIndex < 0 || macroIndex >= state.macros.length) return;
    state.macros[macroIndex]
      ..used = false
      ..name = ''
      ..description = ''
      ..running = false
      ..recording = false;
    _simMacroRecordedSteps.remove(macroIndex);
    await dispatchSet(GoStreamActionId.removeMacro, <dynamic>[macroIndex]);
  }

  // --- 9. COLOR GENERATORS, MULTIVIEW & I/O SYSTEM SETTINGS ---
  Future<void> updateColorGenerator(
    int colorIndex, {
    double? hue,
    double? saturation,
    double? brightness,
  }) async {
    if (colorIndex < 0 || colorIndex >= state.colorGenerators.length) return;
    final c = state.colorGenerators[colorIndex];
    if (hue != null) {
      c.hue = hue;
      await dispatchSet(GoStreamActionId.colorHue, <dynamic>[
        colorIndex,
        hue.round(),
      ]);
    }
    if (saturation != null) {
      c.saturation = saturation;
      await dispatchSet(GoStreamActionId.colorSaturation, <dynamic>[
        colorIndex,
        saturation.round(),
      ]);
    }
    if (brightness != null) {
      c.brightness = brightness;
      await dispatchSet(GoStreamActionId.colorBrightness, <dynamic>[
        colorIndex,
        brightness.round(),
      ]);
    }
  }

  Future<void> updateSystemSettings({
    String? deviceName,
    int? multiviewLayout,
    bool? mvMeters,
    bool? mvMarker,
    String? outFormat,
    int? inputMode,
  }) async {
    if (deviceName != null && deviceName.trim().isNotEmpty) {
      state.deviceName = deviceName.trim();
      await dispatchSet(GoStreamActionId.deviceName, <dynamic>[
        state.deviceName,
      ]);
    }
    if (multiviewLayout != null) {
      state.multiviewLayout = multiviewLayout;
      await dispatchSet(GoStreamActionId.multiViewLayout, <dynamic>[
        multiviewLayout,
      ]);
    }
    if (mvMeters != null) {
      state.multiviewMetersEnabled = mvMeters;
      await dispatchSet(GoStreamActionId.mvMeter, <dynamic>[
        0,
        mvMeters ? 1 : 0,
      ]);
    }
    if (mvMarker != null) {
      state.multiviewSafeMarker = mvMarker;
      await dispatchSet(GoStreamActionId.marker, <dynamic>[mvMarker ? 1 : 0]);
    }
    if (outFormat != null) {
      state.outFormat = outFormat;
      await dispatchSet(GoStreamActionId.outFormat, <dynamic>[outFormat]);
    }
    if (inputMode != null) {
      state.inputAssignmentMode = inputMode;
      await dispatchSet(GoStreamActionId.inputMode, <dynamic>[inputMode]);
    }
  }

  Future<void> setVideoOutputRouting(int outputPortId, int sourceId) async {
    state.videoOutRouting[outputPortId] = sourceId;
    await dispatchSet(GoStreamActionId.outSource, <dynamic>[
      outputPortId,
      sourceId,
    ]);
  }

  Future<void> setPortColorSpace(
    int portId,
    String colorSpace, {
    required bool isOutput,
  }) async {
    if (isOutput) {
      state.outputColorSpaces[portId] = colorSpace;
    } else {
      state.inputColorSpaces[portId] = colorSpace;
    }
    await dispatchSet(GoStreamActionId.colorSpace, <dynamic>[
      portId,
      colorSpace,
    ]);
  }

  Future<void> setCustomUmdSourceName(int sourceId, String label) async {
    state.customSourceNames[sourceId] = label.trim();
    final mapStr = <String, String>{};
    state.customSourceNames.forEach((int k, String v) {
      mapStr[k.toString()] = v;
    });
    await _transport.savePreference('custom_umd_labels', jsonEncode(mapStr));
    await dispatchSet(GoStreamActionId.srcName, <dynamic>[
      sourceId,
      label.trim(),
    ]);
  }

  Future<void> connectNdiSource(String name, String address) async {
    state.ndiSourceName = name;
    state.ndiSourceAddress = address;
    await dispatchSet(GoStreamActionId.ndiConnect, <dynamic>[name, address]);
  }

  // Helpers
  UskSlotState _uskAt(int idx) {
    final safe = idx.clamp(0, state.uskSlots.length - 1);
    return state.uskSlots[safe];
  }

  DskSlotState _dskAt(int idx) {
    final safe = idx.clamp(0, state.dskSlots.length - 1);
    return state.dskSlots[safe];
  }

  AudioChannelState _audioAt(int sourceId) {
    return state.audioChannels.putIfAbsent(
      sourceId,
      () => AudioChannelState(sourceId: sourceId),
    );
  }

  int _toInt(dynamic v, {int fallback = 0}) {
    if (v is int) return v;
    if (v is double) return v.round();
    if (v is bool) return v ? 1 : 0;
    return int.tryParse(v.toString()) ?? fallback;
  }

  double _toDouble(dynamic v, {double fallback = 0.0}) {
    if (v is double) return v;
    if (v is int) return v.toDouble();
    return double.tryParse(v.toString()) ?? fallback;
  }

  bool _toBool(dynamic v) {
    if (v is bool) return v;
    if (v is num) return v != 0;
    final s = v.toString().toLowerCase();
    return s == 'true' || s == '1' || s == 'on';
  }

  List<int> _parseIntList(List<dynamic> raw) {
    if (raw.isEmpty) return const <int>[];
    if (raw.length == 1 && raw.first.toString().contains(',')) {
      return raw.first
          .toString()
          .split(',')
          .map((String s) => int.tryParse(s.trim()))
          .whereType<int>()
          .toList();
    }
    return raw
        .map((dynamic e) => int.tryParse(e.toString().trim()))
        .whereType<int>()
        .toList();
  }

  @override
  void notifyListeners() {
    ptz.syncWithSwitcherBus(pgmSrc: state.pgmSrc, pvwSrc: state.pvwSrc);
    super.notifyListeners();
  }

  @override
  void dispose() {
    _stopSimulator();
    _cmdSub?.cancel();
    _statusSub?.cancel();
    _errSub?.cancel();
    _logSub?.cancel();
    _tallySub?.cancel();
    ptz.dispose();
    _transport.dispose();
    super.dispose();
  }
}
