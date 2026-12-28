import 'dart:async';

import 'gostream_packet.dart';
import 'gostream_transport_stub.dart'
    if (dart.library.io) 'gostream_transport_io.dart';

enum GoStreamConnectionPhase {
  disconnected,
  connecting,
  syncing,
  connected,
  simulator,
  error,
}

class DiscoveredGoStreamDevice {
  final String name;
  final String address;
  final int port;
  final String discoveryMethod;
  final String? modelLabel;
  final String? firmwareVersion;
  final int? latencyMs;

  const DiscoveredGoStreamDevice({
    required this.name,
    required this.address,
    this.port = GoStreamPacketCodec.defaultTcpPort,
    required this.discoveryMethod,
    this.modelLabel,
    this.firmwareVersion,
    this.latencyMs,
  });

  String get key => '$address:$port';
}

class PacketLogEntry {
  final DateTime timestamp;
  final bool outgoing;
  final GoStreamCommand command;
  final String transport;

  const PacketLogEntry({
    required this.timestamp,
    required this.outgoing,
    required this.command,
    this.transport = 'TCP:19010',
  });
}

abstract class GoStreamTransport {
  factory GoStreamTransport() => createGoStreamTransport();

  Stream<List<GoStreamCommand>> get commandStream;
  Stream<GoStreamConnectionPhase> get statusStream;
  Stream<String> get errorStream;
  Stream<PacketLogEntry> get packetLogStream;
  Stream<({List<int> pgm, List<int> pvw})> get udpTallyStream;

  bool get isConnected;
  String get currentHost;
  int get currentPort;

  Future<void> connect(
    String host, {
    int port = GoStreamPacketCodec.defaultTcpPort,
    bool autoReconnect = true,
    bool enableUdpTally = true,
  });

  Future<void> disconnect();

  Future<bool> sendCommand(GoStreamCommand command);
  Future<bool> sendCommands(List<GoStreamCommand> commands);

  /// Scans the current Android Wi-Fi/Ethernet LAN using both mDNS/NSD
  /// (`_oseectrl._tcp`) and concurrent TCP port 19010 subnet probing.
  Future<List<DiscoveredGoStreamDevice>> discoverDevices({
    void Function(double progress, String status)? onProgress,
    String? subnetHint,
  });

  /// Requests Android system to keep the screen awake during live production.
  Future<void> setKeepScreenOn(bool enabled);

  /// Persists JSON configuration locally on the Android device.
  Future<void> savePreference(String key, String value);
  Future<String?> loadPreference(String key);

  void dispose();
}
