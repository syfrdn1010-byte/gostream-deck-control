// Models for LAN IP PTZ Camera Control integrated with OSEE GoStream Deck.

enum PtzProtocolType {
  sonyViscaIp(
    'sony_visca_ip',
    'Sony VISCA over IP (UDP)',
    52381,
    '8-byte Sony header + VISCA payload (default UDP 52381)',
  ),
  viscaUdp(
    'visca_udp',
    'VISCA Raw UDP (PTZOptics)',
    1259,
    'Raw VISCA over UDP (PTZOptics / Feelworld / Avkans, port 1259)',
  ),
  viscaTcp(
    'visca_tcp',
    'VISCA Raw TCP',
    5678,
    'Raw VISCA over TCP (PTZOptics / Generic IP PTZ, port 5678)',
  ),
  onvif(
    'onvif',
    'ONVIF Profile S (SOAP)',
    80,
    'Standard ONVIF PTZ SOAP over HTTP (port 80 / 8000 / 2000)',
  ),
  httpCgi(
    'http_cgi',
    'HTTP CGI (PTZOptics/Generic)',
    80,
    'HTTP CGI /cgi-bin/ptzctrl.cgi (port 80)',
  );

  final String id;
  final String label;
  final int defaultPort;
  final String description;

  const PtzProtocolType(
    this.id,
    this.label,
    this.defaultPort,
    this.description,
  );

  static PtzProtocolType fromId(String? id) {
    for (final v in PtzProtocolType.values) {
      if (v.id == id) return v;
    }
    return PtzProtocolType.sonyViscaIp;
  }
}

enum PtzFollowMode {
  manual('manual', 'Manual Select'),
  followPvw('follow_pvw', 'Follow PVW'),
  followPgm('follow_pgm', 'Follow PGM');

  final String id;
  final String label;

  const PtzFollowMode(this.id, this.label);

  static PtzFollowMode fromId(String? id) {
    for (final v in PtzFollowMode.values) {
      if (v.id == id) return v;
    }
    return PtzFollowMode.manual;
  }
}

class PtzCameraProfile {
  final int slot; // 1..7
  final String name;
  final int? linkedSourceId; // e.g. IN1=1..IN4=4, AUX1=4001
  final String host;
  final int port;
  final PtzProtocolType protocol;
  final int cameraAddress; // 1..7 for VISCA (0x81..0x87)
  final String username;
  final String password;
  final String onvifPath;
  final String onvifProfileToken;
  final bool invertPan;
  final bool invertTilt;
  final Map<int, String> presetNames;
  final List<int> savedPresets;

  const PtzCameraProfile({
    required this.slot,
    required this.name,
    this.linkedSourceId,
    required this.host,
    required this.port,
    this.protocol = PtzProtocolType.sonyViscaIp,
    this.cameraAddress = 1,
    this.username = 'admin',
    this.password = '',
    this.onvifPath = '/onvif/ptz_service',
    this.onvifProfileToken = 'Profile_1',
    this.invertPan = false,
    this.invertTilt = false,
    this.presetNames = const <int, String>{},
    this.savedPresets = const <int>[1, 2, 3],
  });

  PtzCameraProfile copyWith({
    int? slot,
    String? name,
    int? linkedSourceId,
    bool clearLinkedSource = false,
    String? host,
    int? port,
    PtzProtocolType? protocol,
    int? cameraAddress,
    String? username,
    String? password,
    String? onvifPath,
    String? onvifProfileToken,
    bool? invertPan,
    bool? invertTilt,
    Map<int, String>? presetNames,
    List<int>? savedPresets,
  }) {
    return PtzCameraProfile(
      slot: slot ?? this.slot,
      name: name ?? this.name,
      linkedSourceId: clearLinkedSource
          ? null
          : (linkedSourceId ?? this.linkedSourceId),
      host: host ?? this.host,
      port: port ?? this.port,
      protocol: protocol ?? this.protocol,
      cameraAddress: (cameraAddress ?? this.cameraAddress).clamp(1, 7),
      username: username ?? this.username,
      password: password ?? this.password,
      onvifPath: onvifPath ?? this.onvifPath,
      onvifProfileToken: onvifProfileToken ?? this.onvifProfileToken,
      invertPan: invertPan ?? this.invertPan,
      invertTilt: invertTilt ?? this.invertTilt,
      presetNames: presetNames ?? this.presetNames,
      savedPresets: savedPresets ?? this.savedPresets,
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'slot': slot,
    'name': name,
    'linkedSourceId': linkedSourceId,
    'host': host,
    'port': port,
    'protocol': protocol.id,
    'cameraAddress': cameraAddress,
    'username': username,
    'password': password,
    'onvifPath': onvifPath,
    'onvifProfileToken': onvifProfileToken,
    'invertPan': invertPan,
    'invertTilt': invertTilt,
    'presetNames': presetNames.map(
      (int k, String v) => MapEntry<String, String>(k.toString(), v),
    ),
    'savedPresets': savedPresets,
  };

  factory PtzCameraProfile.fromJson(Map<String, dynamic> json) {
    final protocol = PtzProtocolType.fromId(json['protocol']?.toString());
    final rawNames = json['presetNames'];
    final parsedNames = <int, String>{};
    if (rawNames is Map) {
      rawNames.forEach((dynamic k, dynamic v) {
        final idx = int.tryParse(k.toString());
        if (idx != null && v != null) {
          parsedNames[idx] = v.toString();
        }
      });
    }
    final rawSaved = json['savedPresets'];
    final parsedSaved = rawSaved is List
        ? rawSaved
              .map((dynamic e) => int.tryParse(e.toString()))
              .whereType<int>()
              .toList()
        : <int>[1, 2, 3];

    return PtzCameraProfile(
      slot: (json['slot'] as num?)?.toInt() ?? 1,
      name: json['name']?.toString() ?? 'CAM 1',
      linkedSourceId: (json['linkedSourceId'] as num?)?.toInt(),
      host: json['host']?.toString() ?? '192.168.1.91',
      port: (json['port'] as num?)?.toInt() ?? protocol.defaultPort,
      protocol: protocol,
      cameraAddress: ((json['cameraAddress'] as num?)?.toInt() ?? 1).clamp(
        1,
        7,
      ),
      username: json['username']?.toString() ?? 'admin',
      password: json['password']?.toString() ?? '',
      onvifPath: json['onvifPath']?.toString() ?? '/onvif/ptz_service',
      onvifProfileToken: json['onvifProfileToken']?.toString() ?? 'Profile_1',
      invertPan: json['invertPan'] == true,
      invertTilt: json['invertTilt'] == true,
      presetNames: parsedNames,
      savedPresets: parsedSaved,
    );
  }
}

class PtzSimulatedPose {
  double pan; // -1.0 .. 1.0
  double tilt; // -1.0 .. 1.0
  double zoom; // 0.0 .. 1.0

  PtzSimulatedPose({this.pan = 0.0, this.tilt = 0.0, this.zoom = 0.25});

  PtzSimulatedPose copy() => PtzSimulatedPose(pan: pan, tilt: tilt, zoom: zoom);
}

class PtzCameraRuntimeState {
  bool autoFocus = true;
  String whiteBalance = 'Auto';
  String exposureMode = 'Auto';
  bool backlightComp = false;
  bool powerOn = true;
  bool osdOpen = false;
  int? activePreset;
  double panPosition = 0.0; // -1.0 .. 1.0 (visual/simulated indicator)
  double tiltPosition = 0.0; // -1.0 .. 1.0
  double zoomPosition = 0.25; // 0.0 .. 1.0
  String lastCommandSummary = 'Idle';
  String? lastError;
  DateTime? lastCommandAt;
  final Map<int, PtzSimulatedPose> simulatedPresets = <int, PtzSimulatedPose>{
    1: PtzSimulatedPose(pan: 0.0, tilt: 0.0, zoom: 0.15),
    2: PtzSimulatedPose(pan: -0.45, tilt: 0.12, zoom: 0.55),
    3: PtzSimulatedPose(pan: 0.45, tilt: -0.08, zoom: 0.72),
  };
}

class DiscoveredPtzCamera {
  final String host;
  final int port;
  final PtzProtocolType protocol;
  final String name;
  final String discoveryMethod;
  final String? onvifPath;

  const DiscoveredPtzCamera({
    required this.host,
    required this.port,
    required this.protocol,
    required this.name,
    required this.discoveryMethod,
    this.onvifPath,
  });

  String get key => '$host:$port:${protocol.id}';
}
