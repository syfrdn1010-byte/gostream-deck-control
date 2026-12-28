import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

import 'gostream_constants.dart';
import 'gostream_packet.dart';
import 'gostream_transport.dart';

GoStreamTransport createGoStreamTransport() => GoStreamIoTransport();

class GoStreamIoTransport implements GoStreamTransport {
  static const MethodChannel _androidChannel = MethodChannel(
    'com.oseecontrol.gostream/network',
  );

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

  final GoStreamStreamDecoder _decoder = GoStreamStreamDecoder();
  final Map<String, String> _memoryPrefs = <String, String>{};

  Socket? _socket;
  StreamSubscription<Uint8List>? _socketSub;
  RawDatagramSocket? _udpTallySocket;
  Timer? _reconnectTimer;
  Timer? _tallyPollTimer;

  bool _connected = false;
  bool _autoReconnect = true;
  bool _manualDisconnect = false;
  String _host = '';
  int _port = GoStreamPacketCodec.defaultTcpPort;

  List<int> _lastUdpPgm = const <int>[];
  List<int> _lastUdpPvw = const <int>[];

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
  bool get isConnected => _connected;

  @override
  String get currentHost => _host;

  @override
  int get currentPort => _port;

  @override
  Future<void> connect(
    String host, {
    int port = GoStreamPacketCodec.defaultTcpPort,
    bool autoReconnect = true,
    bool enableUdpTally = true,
  }) async {
    _manualDisconnect = false;
    _reconnectTimer?.cancel();
    await _closeSocketOnly();

    _host = host.trim();
    _port = port;
    _autoReconnect = autoReconnect;
    _decoder.reset();

    if (_host.isEmpty) {
      _statusCtrl.add(GoStreamConnectionPhase.error);
      _errorCtrl.add('Alamat IP GoStream Deck tidak boleh kosong.');
      return;
    }

    _statusCtrl.add(GoStreamConnectionPhase.connecting);

    try {
      final sock = await Socket.connect(
        _host,
        _port,
        timeout: const Duration(seconds: 4),
      );
      sock.setOption(SocketOption.tcpNoDelay, true);
      _socket = sock;
      _connected = true;
      _statusCtrl.add(GoStreamConnectionPhase.connected);

      _socketSub = sock.listen(
        (Uint8List data) {
          final commands = _decoder.addChunk(data);
          if (commands.isNotEmpty) {
            final now = DateTime.now();
            for (final c in commands) {
              _packetLogCtrl.add(
                PacketLogEntry(
                  timestamp: now,
                  outgoing: false,
                  command: c,
                  transport: 'TCP:$_port',
                ),
              );
            }
            _cmdCtrl.add(commands);
          }
        },
        onError: (Object err) {
          _handleSocketClosed('Koneksi TCP terputus: $err');
        },
        onDone: () {
          _handleSocketClosed('GoStream Deck menutup sesi TCP.');
        },
        cancelOnError: false,
      );

      if (enableUdpTally) {
        await _startUdpTally(_host);
      }
    } catch (e) {
      _connected = false;
      _statusCtrl.add(GoStreamConnectionPhase.error);
      _errorCtrl.add('Gagal terhubung ke $_host:$_port ($e)');
      if (_autoReconnect && !_manualDisconnect) {
        _scheduleReconnect();
      }
    }
  }

  void _handleSocketClosed(String reason) {
    final wasConnected = _connected;
    _connected = false;
    _closeSocketOnly();
    if (!_manualDisconnect) {
      _statusCtrl.add(GoStreamConnectionPhase.disconnected);
      if (wasConnected) {
        _errorCtrl.add(reason);
      }
      if (_autoReconnect) {
        _scheduleReconnect();
      }
    }
  }

  void _scheduleReconnect() {
    _reconnectTimer?.cancel();
    if (_manualDisconnect || _host.isEmpty) return;
    _reconnectTimer = Timer(const Duration(seconds: 3), () {
      if (!_manualDisconnect && !_connected && _host.isNotEmpty) {
        connect(_host, port: _port, autoReconnect: _autoReconnect);
      }
    });
  }

  Future<void> _startUdpTally(String targetHost) async {
    await _stopUdpTally();
    try {
      await _invokeAndroid('setMulticastLock', <String, dynamic>{
        'enabled': true,
      });
      final udp = await RawDatagramSocket.bind(
        InternetAddress.anyIPv4,
        GoStreamPacketCodec.tallyUdpReadPort,
        reuseAddress: true,
      );
      udp.broadcastEnabled = true;
      _udpTallySocket = udp;

      udp.listen((RawSocketEvent event) {
        if (event == RawSocketEvent.read) {
          final dg = udp.receive();
          if (dg == null || dg.data.isEmpty) return;
          _parseUdpTallyPayload(dg.data);
        }
      });

      final dest = InternetAddress.tryParse(targetHost);
      if (dest != null) {
        _sendUdpTallyPoll(dest);
        _tallyPollTimer = Timer.periodic(const Duration(seconds: 5), (_) {
          _sendUdpTallyPoll(dest);
        });
      }
    } catch (_) {
      // UDP port 19019 might already be bound; TCP tally state still works seamlessly.
    }
  }

  void _sendUdpTallyPoll(InternetAddress dest) {
    final udp = _udpTallySocket;
    if (udp == null) return;
    try {
      final pgmQuery = utf8.encode('{"id":"pgmTally","type":"get","value":[]}');
      final pvwQuery = utf8.encode('{"id":"pvwTally","type":"get","value":[]}');
      udp.send(pgmQuery, dest, GoStreamPacketCodec.tallyUdpSendPort);
      udp.send(pvwQuery, dest, GoStreamPacketCodec.tallyUdpSendPort);
    } catch (_) {}
  }

  void _parseUdpTallyPayload(Uint8List bytes) {
    try {
      // Supports both plain JSON UDP tally packets and binary CRC16 framed packets
      GoStreamCommand? cmd;
      if (bytes.length >= 7 &&
          bytes[0] == GoStreamPacketCodec.head1 &&
          bytes[1] == GoStreamPacketCodec.head2) {
        cmd = GoStreamPacketCodec.unpackSingleFrame(bytes);
      } else {
        final txt = utf8.decode(bytes, allowMalformed: true).trim();
        final decoded = jsonDecode(txt);
        if (decoded is Map<String, dynamic>) {
          cmd = GoStreamCommand.fromJson(decoded);
        }
      }
      if (cmd == null) return;

      _packetLogCtrl.add(
        PacketLogEntry(
          timestamp: DateTime.now(),
          outgoing: false,
          command: cmd,
          transport: 'UDP:19019',
        ),
      );

      final ids = (cmd.value ?? const <dynamic>[])
          .map((dynamic e) => int.tryParse(e.toString()) ?? -1)
          .where((int v) => v >= 0)
          .toList();
      if (cmd.id == GoStreamActionId.pgmTally) {
        _lastUdpPgm = ids;
        _udpTallyCtrl.add((pgm: _lastUdpPgm, pvw: _lastUdpPvw));
      } else if (cmd.id == GoStreamActionId.pvwTally) {
        _lastUdpPvw = ids;
        _udpTallyCtrl.add((pgm: _lastUdpPgm, pvw: _lastUdpPvw));
      }
    } catch (_) {}
  }

  Future<void> _stopUdpTally() async {
    _tallyPollTimer?.cancel();
    _tallyPollTimer = null;
    try {
      _udpTallySocket?.close();
    } catch (_) {}
    _udpTallySocket = null;
  }

  Future<void> _closeSocketOnly() async {
    await _socketSub?.cancel();
    _socketSub = null;
    try {
      await _socket?.close();
      _socket?.destroy();
    } catch (_) {}
    _socket = null;
    await _stopUdpTally();
  }

  @override
  Future<void> disconnect() async {
    _manualDisconnect = true;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _connected = false;
    await _closeSocketOnly();
    _statusCtrl.add(GoStreamConnectionPhase.disconnected);
  }

  @override
  Future<bool> sendCommand(GoStreamCommand command) async {
    final sock = _socket;
    if (!_connected || sock == null) return false;
    try {
      final bytes = GoStreamPacketCodec.encodeCommand(command);
      sock.add(bytes);
      _packetLogCtrl.add(
        PacketLogEntry(
          timestamp: DateTime.now(),
          outgoing: true,
          command: command,
          transport: 'TCP:$_port',
        ),
      );
      return true;
    } catch (e) {
      _handleSocketClosed('Gagal mengirim paket TCP: $e');
      return false;
    }
  }

  @override
  Future<bool> sendCommands(List<GoStreamCommand> commands) async {
    final sock = _socket;
    if (!_connected || sock == null || commands.isEmpty) return false;
    try {
      final bytes = GoStreamPacketCodec.encodeCommands(commands);
      sock.add(bytes);
      final now = DateTime.now();
      for (final c in commands) {
        _packetLogCtrl.add(
          PacketLogEntry(
            timestamp: now,
            outgoing: true,
            command: c,
            transport: 'TCP:$_port',
          ),
        );
      }
      return true;
    } catch (e) {
      _handleSocketClosed('Gagal mengirim batch paket TCP: $e');
      return false;
    }
  }

  @override
  Future<List<DiscoveredGoStreamDevice>> discoverDevices({
    void Function(double progress, String status)? onProgress,
    String? subnetHint,
  }) async {
    final results = <String, DiscoveredGoStreamDevice>{};
    onProgress?.call(0.08, 'Memindai layanan mDNS/Bonjour (_oseectrl._tcp)...');

    // 1. Native Android NSD discovery (_oseectrl._tcp.)
    final nsdRaw = await _invokeAndroid('discoverNsd', <String, dynamic>{
      'timeoutMs': 1800,
    });
    if (nsdRaw is List) {
      for (final item in nsdRaw) {
        if (item is Map) {
          final addr = (item['address'] ?? '').toString().trim();
          final port =
              int.tryParse((item['port'] ?? '19010').toString()) ??
              GoStreamPacketCodec.defaultTcpPort;
          final name = (item['name'] ?? 'OSEE GoStream Deck').toString();
          if (addr.isNotEmpty) {
            final probed = await _probeGoStreamHost(
              addr,
              port: port,
              fallbackName: name,
              method: 'mDNS (_oseectrl._tcp)',
            );
            results['$addr:$port'] =
                probed ??
                DiscoveredGoStreamDevice(
                  name: name,
                  address: addr,
                  port: port,
                  discoveryMethod: 'mDNS (_oseectrl._tcp)',
                );
          }
        }
      }
    }

    // 2. Determine local IPv4 subnets on Wi-Fi / Ethernet
    final localIps = <String>{};
    final nativeIps = await _invokeAndroid('getLocalIpv4List');
    if (nativeIps is List) {
      for (final ip in nativeIps) {
        final s = ip.toString().trim();
        if (_isPrivateIpv4(s)) localIps.add(s);
      }
    }
    try {
      final interfaces = await NetworkInterface.list(
        type: InternetAddressType.IPv4,
        includeLoopback: false,
      );
      for (final iface in interfaces) {
        for (final addr in iface.addresses) {
          if (_isPrivateIpv4(addr.address)) {
            localIps.add(addr.address);
          }
        }
      }
    } catch (_) {}

    final subnets = <String>{};
    if (subnetHint != null && subnetHint.trim().isNotEmpty) {
      final parts = subnetHint.trim().split('.');
      if (parts.length >= 3) {
        subnets.add('${parts[0]}.${parts[1]}.${parts[2]}');
      }
    }
    for (final ip in localIps) {
      final parts = ip.split('.');
      if (parts.length == 4) {
        subnets.add('${parts[0]}.${parts[1]}.${parts[2]}');
      }
    }
    if (subnets.isEmpty) {
      subnets.add('192.168.1');
    }

    // 3. Fast batched TCP port 19010 subnet scan with GoStream binary handshake
    final candidates = <String>[];
    for (final prefix in subnets) {
      for (int hostId = 1; hostId <= 254; hostId++) {
        final ip = '$prefix.$hostId';
        if (!localIps.contains(ip)) {
          candidates.add(ip);
        }
      }
    }

    const int batchSize = 42;
    for (int i = 0; i < candidates.length; i += batchSize) {
      final end = (i + batchSize < candidates.length)
          ? i + batchSize
          : candidates.length;
      final slice = candidates.sublist(i, end);
      final pct = 0.20 + (0.78 * (i / candidates.length));
      onProgress?.call(
        pct,
        'Memindai jaringan lokal port 19010 (${slice.first} – ${slice.last})...',
      );

      final foundBatch = await Future.wait(
        slice.map(
          (ip) => _probeGoStreamHost(
            ip,
            port: GoStreamPacketCodec.defaultTcpPort,
            method: 'LAN Scan (TCP 19010)',
          ),
        ),
      );

      for (final dev in foundBatch) {
        if (dev != null) {
          results[dev.key] = dev;
        }
      }
    }

    onProgress?.call(
      1.0,
      results.isEmpty
          ? 'Pemindaian selesai. Masukkan IP manual atau coba Simulator.'
          : 'Ditemukan ${results.length} perangkat OSEE GoStream di jaringan.',
    );
    return results.values.toList();
  }

  Future<DiscoveredGoStreamDevice?> _probeGoStreamHost(
    String ip, {
    int port = GoStreamPacketCodec.defaultTcpPort,
    String? fallbackName,
    required String method,
  }) async {
    Socket? probeSock;
    final sw = Stopwatch()..start();
    try {
      probeSock = await Socket.connect(
        ip,
        port,
        timeout: const Duration(milliseconds: 360),
      );
      final latency = sw.elapsedMilliseconds;
      probeSock.setOption(SocketOption.tcpNoDelay, true);

      final decoder = GoStreamStreamDecoder();
      String? devName;
      String? fwVer;
      GoStreamModelType? model;

      final completer = Completer<void>();
      final sub = probeSock.listen(
        (Uint8List chunk) {
          final cmds = decoder.addChunk(chunk);
          for (final c in cmds) {
            if (c.id == GoStreamActionId.deviceName &&
                c.value != null &&
                c.value!.isNotEmpty) {
              devName = c.value!.first.toString();
            } else if (c.id == GoStreamActionId.fwVersion &&
                c.value != null &&
                c.value!.isNotEmpty) {
              fwVer = c.value!.first.toString();
            } else if (c.id == GoStreamActionId.deviceType &&
                c.value != null &&
                c.value!.isNotEmpty) {
              final code = int.tryParse(c.value!.first.toString()) ?? 0;
              model = GoStreamModelType.fromCode(code);
            }
          }
          if (devName != null && model != null && !completer.isCompleted) {
            completer.complete();
          }
        },
        onError: (_) {
          if (!completer.isCompleted) completer.complete();
        },
        onDone: () {
          if (!completer.isCompleted) completer.complete();
        },
      );

      probeSock.add(
        GoStreamPacketCodec.encodeCommands(const <GoStreamCommand>[
          GoStreamCommand(
            id: GoStreamActionId.deviceName,
            type: GoStreamReqType.get,
          ),
          GoStreamCommand(
            id: GoStreamActionId.deviceType,
            type: GoStreamReqType.get,
          ),
          GoStreamCommand(
            id: GoStreamActionId.fwVersion,
            type: GoStreamReqType.get,
          ),
        ]),
      );

      await completer.future.timeout(
        const Duration(milliseconds: 450),
        onTimeout: () {},
      );
      await sub.cancel();

      return DiscoveredGoStreamDevice(
        name: (devName != null && devName!.trim().isNotEmpty)
            ? devName!
            : (fallbackName ?? model?.displayName ?? 'OSEE GoStream Deck'),
        address: ip,
        port: port,
        discoveryMethod: method,
        modelLabel: model?.displayName ?? 'OSEE GoStream',
        firmwareVersion: fwVer,
        latencyMs: latency,
      );
    } catch (_) {
      return null;
    } finally {
      try {
        probeSock?.destroy();
      } catch (_) {}
    }
  }

  bool _isPrivateIpv4(String ip) {
    return ip.startsWith('192.168.') ||
        ip.startsWith('10.') ||
        RegExp(r'^172\.(1[6-9]|2[0-9]|3[0-1])\.').hasMatch(ip);
  }

  Future<dynamic> _invokeAndroid(
    String method, [
    Map<String, dynamic>? args,
  ]) async {
    try {
      if (!Platform.isAndroid) return null;
      return await _androidChannel.invokeMethod<dynamic>(method, args);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<void> setKeepScreenOn(bool enabled) async {
    await _invokeAndroid('setKeepScreenOn', <String, dynamic>{
      'enabled': enabled,
    });
  }

  @override
  Future<void> savePreference(String key, String value) async {
    _memoryPrefs[key] = value;
    if (Platform.isAndroid) {
      await _invokeAndroid('savePref', <String, dynamic>{
        'key': key,
        'value': value,
      });
    }
  }

  @override
  Future<String?> loadPreference(String key) async {
    if (Platform.isAndroid) {
      final res = await _invokeAndroid('loadPref', <String, dynamic>{
        'key': key,
      });
      if (res is String) {
        _memoryPrefs[key] = res;
        return res;
      }
    }
    return _memoryPrefs[key];
  }

  @override
  void dispose() {
    _manualDisconnect = true;
    _reconnectTimer?.cancel();
    _closeSocketOnly();
    _cmdCtrl.close();
    _statusCtrl.close();
    _errorCtrl.close();
    _packetLogCtrl.close();
    _udpTallyCtrl.close();
  }
}
