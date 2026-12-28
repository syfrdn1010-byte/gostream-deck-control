import 'dart:async';

import 'gostream_packet.dart';
import 'gostream_transport.dart';

GoStreamTransport createGoStreamTransport() => GoStreamStubTransport();

/// Web-safe fallback transport (uses the in-memory GoStream simulator engine
/// when running in browser preview, while Android APK uses dart:io sockets).
class GoStreamStubTransport implements GoStreamTransport {
  final StreamController<List<GoStreamCommand>> _cmdCtrl =
      StreamController<List<GoStreamCommand>>.broadcast();
  final StreamController<GoStreamConnectionPhase> _statusCtrl =
      StreamController<GoStreamConnectionPhase>.broadcast();
  final StreamController<String> _errorCtrl =
      StreamController<String>.broadcast();
  final StreamController<PacketLogEntry> _packetLogCtrl =
      StreamController<PacketLogEntry>.broadcast();
  final StreamController<({List<int> pgm, List<int> pvw})> _udpTallyCtrl =
      StreamController<({List<int> pgm, List<int> pvw})>.broadcast();

  final Map<String, String> _prefs = <String, String>{};

  @override
  Stream<List<GoStreamCommand>> get commandStream => _cmdCtrl.stream;

  @override
  Stream<GoStreamConnectionPhase> get statusStream => _statusCtrl.stream;

  @override
  Stream<String> get errorStream => _errorCtrl.stream;

  @override
  Stream<PacketLogEntry> get packetLogStream => _packetLogCtrl.stream;

  @override
  Stream<({List<int> pgm, List<int> pvw})> get udpTallyStream =>
      _udpTallyCtrl.stream;

  @override
  bool get isConnected => false;

  @override
  String get currentHost => '';

  @override
  int get currentPort => GoStreamPacketCodec.defaultTcpPort;

  @override
  Future<void> connect(
    String host, {
    int port = GoStreamPacketCodec.defaultTcpPort,
    bool autoReconnect = true,
    bool enableUdpTally = true,
  }) async {
    _statusCtrl.add(GoStreamConnectionPhase.error);
    _errorCtrl.add(
      'Raw TCP socket hanya tersedia di aplikasi Android APK. Gunakan mode Simulator di preview Web.',
    );
  }

  @override
  Future<void> disconnect() async {
    _statusCtrl.add(GoStreamConnectionPhase.disconnected);
  }

  @override
  Future<bool> sendCommand(GoStreamCommand command) async => false;

  @override
  Future<bool> sendCommands(List<GoStreamCommand> commands) async => false;

  @override
  Future<List<DiscoveredGoStreamDevice>> discoverDevices({
    void Function(double progress, String status)? onProgress,
    String? subnetHint,
  }) async {
    onProgress?.call(1.0, 'Gunakan aplikasi Android untuk scan Wi-Fi/LAN.');
    return const <DiscoveredGoStreamDevice>[];
  }

  @override
  Future<void> setKeepScreenOn(bool enabled) async {}

  @override
  Future<void> savePreference(String key, String value) async {
    _prefs[key] = value;
  }

  @override
  Future<String?> loadPreference(String key) async => _prefs[key];

  @override
  void dispose() {
    _cmdCtrl.close();
    _statusCtrl.close();
    _errorCtrl.close();
    _packetLogCtrl.close();
    _udpTallyCtrl.close();
  }
}
