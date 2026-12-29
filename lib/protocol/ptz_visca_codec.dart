import 'dart:typed_data';

import '../models/ptz_models.dart';

/// Pan direction codes for VISCA Pan-Tilt Drive (8x 01 06 01 VV WW DD EE FF).
enum PtzPanDirection {
  left(0x01, 'left'),
  right(0x02, 'right'),
  stop(0x03, 'stop');

  final int viscaCode;
  final String cgiName;
  const PtzPanDirection(this.viscaCode, this.cgiName);
}

/// Tilt direction codes for VISCA Pan-Tilt Drive.
enum PtzTiltDirection {
  up(0x01, 'up'),
  down(0x02, 'down'),
  stop(0x03, 'stop');

  final int viscaCode;
  final String cgiName;
  const PtzTiltDirection(this.viscaCode, this.cgiName);
}

/// Pure-Dart encoder for Sony VISCA, Sony VISCA over IP (UDP 52381),
/// ONVIF Profile S SOAP envelopes, and PTZOptics/generic HTTP CGI commands.
class PtzProtocolCodec {
  PtzProtocolCodec._();

  static int _addrByte(int cameraAddress) => 0x80 | cameraAddress.clamp(1, 7);

  /// Wraps a raw VISCA command (`8x ... FF`) in Sony's 8-byte VISCA-over-IP
  /// header (`0x01 0x00 <len_hi> <len_lo> <seq_u32_be>`).
  static Uint8List wrapSonyViscaIp(
    Uint8List viscaPayload, {
    required int sequenceNumber,
    int payloadTypeHi = 0x01,
    int payloadTypeLo = 0x00,
  }) {
    final total = Uint8List(8 + viscaPayload.length);
    final bd = ByteData.sublistView(total);
    total[0] = payloadTypeHi;
    total[1] = payloadTypeLo;
    bd.setUint16(2, viscaPayload.length, Endian.big);
    bd.setUint32(4, sequenceNumber & 0xFFFFFFFF, Endian.big);
    total.setRange(8, total.length, viscaPayload);
    return total;
  }

  /// VISCA Pan/Tilt Drive: `8x 01 06 01 VV WW DD EE FF`
  /// - [panSpeed]: 1..24 (`0x01..0x18`)
  /// - [tiltSpeed]: 1..20 (`0x01..0x14`)
  static Uint8List viscaPanTiltDrive({
    int cameraAddress = 1,
    required int panSpeed,
    required int tiltSpeed,
    required PtzPanDirection pan,
    required PtzTiltDirection tilt,
  }) {
    final vv = panSpeed.clamp(1, 0x18);
    final ww = tiltSpeed.clamp(1, 0x14);
    return Uint8List.fromList(<int>[
      _addrByte(cameraAddress),
      0x01,
      0x06,
      0x01,
      vv,
      ww,
      pan.viscaCode,
      tilt.viscaCode,
      0xFF,
    ]);
  }

  static Uint8List viscaPanTiltStop({
    int cameraAddress = 1,
    int panSpeed = 0x08,
    int tiltSpeed = 0x08,
  }) => viscaPanTiltDrive(
    cameraAddress: cameraAddress,
    panSpeed: panSpeed,
    tiltSpeed: tiltSpeed,
    pan: PtzPanDirection.stop,
    tilt: PtzTiltDirection.stop,
  );

  /// VISCA Home: `8x 01 06 04 FF`
  static Uint8List viscaHome({int cameraAddress = 1}) => Uint8List.fromList(
    <int>[_addrByte(cameraAddress), 0x01, 0x06, 0x04, 0xFF],
  );

  /// VISCA Reset Pan/Tilt: `8x 01 06 05 FF`
  static Uint8List viscaReset({int cameraAddress = 1}) => Uint8List.fromList(
    <int>[_addrByte(cameraAddress), 0x01, 0x06, 0x05, 0xFF],
  );

  /// VISCA Zoom Tele (variable speed 0..7): `8x 01 04 07 2p FF`
  static Uint8List viscaZoomTele({int cameraAddress = 1, int speed = 4}) =>
      Uint8List.fromList(<int>[
        _addrByte(cameraAddress),
        0x01,
        0x04,
        0x07,
        0x20 | speed.clamp(0, 7),
        0xFF,
      ]);

  /// VISCA Zoom Wide (variable speed 0..7): `8x 01 04 07 3p FF`
  static Uint8List viscaZoomWide({int cameraAddress = 1, int speed = 4}) =>
      Uint8List.fromList(<int>[
        _addrByte(cameraAddress),
        0x01,
        0x04,
        0x07,
        0x30 | speed.clamp(0, 7),
        0xFF,
      ]);

  /// VISCA Zoom Stop: `8x 01 04 07 00 FF`
  static Uint8List viscaZoomStop({int cameraAddress = 1}) => Uint8List.fromList(
    <int>[_addrByte(cameraAddress), 0x01, 0x04, 0x07, 0x00, 0xFF],
  );

  /// VISCA Focus Mode: Auto (`02`) or Manual (`03`)
  static Uint8List viscaFocusMode({
    int cameraAddress = 1,
    required bool auto,
  }) => Uint8List.fromList(<int>[
    _addrByte(cameraAddress),
    0x01,
    0x04,
    0x38,
    auto ? 0x02 : 0x03,
    0xFF,
  ]);

  /// VISCA Focus Far (variable speed 0..7): `8x 01 04 08 2p FF`
  static Uint8List viscaFocusFar({int cameraAddress = 1, int speed = 3}) =>
      Uint8List.fromList(<int>[
        _addrByte(cameraAddress),
        0x01,
        0x04,
        0x08,
        0x20 | speed.clamp(0, 7),
        0xFF,
      ]);

  /// VISCA Focus Near (variable speed 0..7): `8x 01 04 08 3p FF`
  static Uint8List viscaFocusNear({int cameraAddress = 1, int speed = 3}) =>
      Uint8List.fromList(<int>[
        _addrByte(cameraAddress),
        0x01,
        0x04,
        0x08,
        0x30 | speed.clamp(0, 7),
        0xFF,
      ]);

  /// VISCA Focus Stop: `8x 01 04 08 00 FF`
  static Uint8List viscaFocusStop({int cameraAddress = 1}) =>
      Uint8List.fromList(<int>[
        _addrByte(cameraAddress),
        0x01,
        0x04,
        0x08,
        0x00,
        0xFF,
      ]);

  /// VISCA One-Push Auto Focus Trigger: `8x 01 04 18 01 FF`
  static Uint8List viscaFocusOnePush({int cameraAddress = 1}) =>
      Uint8List.fromList(<int>[
        _addrByte(cameraAddress),
        0x01,
        0x04,
        0x18,
        0x01,
        0xFF,
      ]);

  /// VISCA Memory Preset Recall (`02`), Set (`01`), or Reset/Clear (`00`).
  /// Uses 0-based hardware slot (`presetNumber - 1`) clamped to `0..127`.
  static Uint8List viscaPreset({
    int cameraAddress = 1,
    required int presetNumber,
    required int mode, // 0x00=Reset, 0x01=Set, 0x02=Recall
  }) {
    final slot = (presetNumber - 1).clamp(0, 127);
    return Uint8List.fromList(<int>[
      _addrByte(cameraAddress),
      0x01,
      0x04,
      0x3F,
      mode & 0xFF,
      slot,
      0xFF,
    ]);
  }

  /// VISCA White Balance Mode: `8x 01 04 35 mm FF`
  static Uint8List viscaWhiteBalance({
    int cameraAddress = 1,
    required String mode,
  }) {
    final code = switch (mode) {
      'Indoor' => 0x01,
      'Outdoor' => 0x02,
      'OnePush' => 0x03,
      'ATW' => 0x04,
      'Manual' => 0x05,
      _ => 0x00, // Auto
    };
    return Uint8List.fromList(<int>[
      _addrByte(cameraAddress),
      0x01,
      0x04,
      0x35,
      code,
      0xFF,
    ]);
  }

  /// VISCA White Balance One-Push Trigger: `8x 01 04 10 05 FF`
  static Uint8List viscaWhiteBalanceOnePushTrigger({int cameraAddress = 1}) =>
      Uint8List.fromList(<int>[
        _addrByte(cameraAddress),
        0x01,
        0x04,
        0x10,
        0x05,
        0xFF,
      ]);

  /// VISCA Exposure Mode: `8x 01 04 39 mm FF`
  static Uint8List viscaExposureMode({
    int cameraAddress = 1,
    required String mode,
  }) {
    final code = switch (mode) {
      'Manual' => 0x03,
      'Shutter' => 0x0A,
      'Iris' => 0x0B,
      'Bright' => 0x0D,
      _ => 0x00, // Auto
    };
    return Uint8List.fromList(<int>[
      _addrByte(cameraAddress),
      0x01,
      0x04,
      0x39,
      code,
      0xFF,
    ]);
  }

  /// VISCA Backlight Compensation: `8x 01 04 33 (02=On|03=Off) FF`
  static Uint8List viscaBacklight({
    int cameraAddress = 1,
    required bool enabled,
  }) => Uint8List.fromList(<int>[
    _addrByte(cameraAddress),
    0x01,
    0x04,
    0x33,
    enabled ? 0x02 : 0x03,
    0xFF,
  ]);

  /// VISCA Camera Power On/Standby: `8x 01 04 00 (02=On|03=Standby) FF`
  static Uint8List viscaPower({int cameraAddress = 1, required bool on}) =>
      Uint8List.fromList(<int>[
        _addrByte(cameraAddress),
        0x01,
        0x04,
        0x00,
        on ? 0x02 : 0x03,
        0xFF,
      ]);

  /// VISCA OSD Menu Toggle: `8x 01 06 06 10 FF`
  static Uint8List viscaOsdToggle({int cameraAddress = 1}) =>
      Uint8List.fromList(<int>[
        _addrByte(cameraAddress),
        0x01,
        0x06,
        0x06,
        0x10,
        0xFF,
      ]);

  /// Formats bytes as uppercase space-separated hex for the live diagnostics bar.
  static String toHex(Uint8List bytes) => bytes
      .map((int b) => b.toRadixString(16).padLeft(2, '0').toUpperCase())
      .join(' ');

  // ---------------------------------------------------------------------------
  // HTTP CGI URL Builder (PTZOptics / Feelworld / Avkans / Generic IP PTZ)
  // ---------------------------------------------------------------------------

  static Uri buildHttpCgiUri(
    PtzCameraProfile profile, {
    required String command,
    List<String> args = const <String>[],
  }) {
    final query = <String>['ptzcmd', command, ...args].join('&');
    return Uri(
      scheme: 'http',
      host: profile.host,
      port: profile.port,
      path: '/cgi-bin/ptzctrl.cgi',
      query: query,
    );
  }

  static String cgiMoveCommand(PtzPanDirection pan, PtzTiltDirection tilt) {
    if (pan == PtzPanDirection.stop && tilt == PtzTiltDirection.stop) {
      return 'ptzstop';
    }
    if (pan == PtzPanDirection.left && tilt == PtzTiltDirection.up) {
      return 'leftup';
    }
    if (pan == PtzPanDirection.right && tilt == PtzTiltDirection.up) {
      return 'rightup';
    }
    if (pan == PtzPanDirection.left && tilt == PtzTiltDirection.down) {
      return 'leftdown';
    }
    if (pan == PtzPanDirection.right && tilt == PtzTiltDirection.down) {
      return 'rightdown';
    }
    if (pan == PtzPanDirection.left) return 'left';
    if (pan == PtzPanDirection.right) return 'right';
    if (tilt == PtzTiltDirection.up) return 'up';
    return 'down';
  }

  // ---------------------------------------------------------------------------
  // ONVIF Profile S SOAP Envelopes
  // ---------------------------------------------------------------------------

  static String _wrapOnvifEnvelope(String bodyXml) =>
      '<?xml version="1.0" encoding="UTF-8"?>'
      '<s:Envelope xmlns:s="http://www.w3.org/2003/05/soap-envelope" '
      'xmlns:tptz="http://www.onvif.org/ver20/ptz/wsdl" '
      'xmlns:tt="http://www.onvif.org/ver10/schema">'
      '<s:Body>$bodyXml</s:Body>'
      '</s:Envelope>';

  static String buildOnvifContinuousMove({
    required String profileToken,
    double panX = 0.0,
    double tiltY = 0.0,
    double zoomX = 0.0,
  }) {
    final px = panX.clamp(-1.0, 1.0).toStringAsFixed(2);
    final ty = tiltY.clamp(-1.0, 1.0).toStringAsFixed(2);
    final zx = zoomX.clamp(-1.0, 1.0).toStringAsFixed(2);
    return _wrapOnvifEnvelope(
      '<tptz:ContinuousMove>'
      '<tptz:ProfileToken>$profileToken</tptz:ProfileToken>'
      '<tptz:Velocity>'
      '<tt:PanTilt x="$px" y="$ty"/>'
      '<tt:Zoom x="$zx"/>'
      '</tptz:Velocity>'
      '</tptz:ContinuousMove>',
    );
  }

  static String buildOnvifStop({
    required String profileToken,
    bool panTilt = true,
    bool zoom = true,
  }) => _wrapOnvifEnvelope(
    '<tptz:Stop>'
    '<tptz:ProfileToken>$profileToken</tptz:ProfileToken>'
    '<tptz:PanTilt>$panTilt</tptz:PanTilt>'
    '<tptz:Zoom>$zoom</tptz:Zoom>'
    '</tptz:Stop>',
  );

  static String buildOnvifGotoHome({required String profileToken}) =>
      _wrapOnvifEnvelope(
        '<tptz:GotoHomePosition>'
        '<tptz:ProfileToken>$profileToken</tptz:ProfileToken>'
        '</tptz:GotoHomePosition>',
      );

  static String buildOnvifGotoPreset({
    required String profileToken,
    required int presetNumber,
  }) => _wrapOnvifEnvelope(
    '<tptz:GotoPreset>'
    '<tptz:ProfileToken>$profileToken</tptz:ProfileToken>'
    '<tptz:PresetToken>$presetNumber</tptz:PresetToken>'
    '</tptz:GotoPreset>',
  );

  static String buildOnvifSetPreset({
    required String profileToken,
    required int presetNumber,
  }) => _wrapOnvifEnvelope(
    '<tptz:SetPreset>'
    '<tptz:ProfileToken>$profileToken</tptz:ProfileToken>'
    '<tptz:PresetToken>$presetNumber</tptz:PresetToken>'
    '</tptz:SetPreset>',
  );
}
