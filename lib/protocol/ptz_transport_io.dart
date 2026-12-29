import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/services.dart';

import '../models/ptz_models.dart';
import 'ptz_transport.dart';
import 'ptz_visca_codec.dart';

PtzTransport createPtzTransport() => IoPtzTransport();

class IoPtzTransport implements PtzTransport {
  static const MethodChannel _netChannel = MethodChannel(
    'com.oseecontrol.gostream/network',
  );

  RawDatagramSocket? _udpSocket;
  final Map<String, int> _sonySeqByCamera = <String, int>{};
  final HttpClient _httpClient = HttpClient()
    ..connectionTimeout = const Duration(milliseconds: 1200)
    ..idleTimeout = const Duration(seconds: 5);

  Future<RawDatagramSocket> _ensureUdpSocket() async {
    final existing = _udpSocket;
    if (existing != null) return existing;
    final sock = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
    _udpSocket = sock;
    return sock;
  }

  int _nextSonySeq(String key) {
    final next = ((_sonySeqByCamera[key] ?? 0) + 1) & 0xFFFFFFFF;
    _sonySeqByCamera[key] = next == 0 ? 1 : next;
    return _sonySeqByCamera[key]!;
  }

  @override
  Future<PtzSendResult> sendVisca(
    PtzCameraProfile profile,
    Uint8List viscaPayload,
  ) async {
    final host = profile.host.trim();
    if (host.isEmpty) {
      return const PtzSendResult(
        ok: false,
        detail: 'No camera IP',
        error: 'IP kamera belum diatur.',
      );
    }

    try {
      final addr =
          InternetAddress.tryParse(host) ??
          (await InternetAddress.lookup(host)).first;

      if (profile.protocol == PtzProtocolType.viscaTcp) {
        final socket = await Socket.connect(
          addr,
          profile.port,
          timeout: const Duration(milliseconds: 900),
        );
        try {
          socket.add(viscaPayload);
          await socket.flush();
        } finally {
          socket.destroy();
        }
        return PtzSendResult(
          ok: true,
          detail: 'TCP:${profile.port} ${PtzProtocolCodec.toHex(viscaPayload)}',
        );
      }

      final sock = await _ensureUdpSocket();
      final Uint8List datagram = profile.protocol == PtzProtocolType.sonyViscaIp
          ? PtzProtocolCodec.wrapSonyViscaIp(
              viscaPayload,
              sequenceNumber: _nextSonySeq('${profile.host}:${profile.port}'),
            )
          : viscaPayload;

      final sent = sock.send(datagram, addr, profile.port);
      if (sent <= 0) {
        return const PtzSendResult(
          ok: false,
          detail: 'UDP send returned 0 bytes',
          error: 'Gagal mengirim paket UDP VISCA.',
        );
      }
      final tag = profile.protocol == PtzProtocolType.sonyViscaIp
          ? 'SONY-UDP:${profile.port}'
          : 'VISCA-UDP:${profile.port}';
      return PtzSendResult(
        ok: true,
        detail: '$tag ${PtzProtocolCodec.toHex(viscaPayload)}',
      );
    } catch (e) {
      return PtzSendResult(
        ok: false,
        detail: 'VISCA Error',
        error: e.toString(),
      );
    }
  }

  @override
  Future<PtzSendResult> sendHttpCgi(PtzCameraProfile profile, Uri uri) async {
    try {
      final req = await _httpClient
          .getUrl(uri)
          .timeout(const Duration(milliseconds: 1200));
      _applyBasicAuth(req, profile);
      final resp = await req.close().timeout(
        const Duration(milliseconds: 1200),
      );
      await resp.drain<void>();
      final ok = resp.statusCode >= 200 && resp.statusCode < 400;
      return PtzSendResult(
        ok: ok,
        detail: 'CGI ${resp.statusCode} ${uri.query}',
        error: ok ? null : 'HTTP ${resp.statusCode}',
      );
    } catch (e) {
      return PtzSendResult(
        ok: false,
        detail: 'HTTP CGI Error',
        error: e.toString(),
      );
    }
  }

  @override
  Future<PtzSendResult> sendOnvifSoap(
    PtzCameraProfile profile, {
    required String soapAction,
    required String bodyXml,
  }) async {
    try {
      final normalizedPath = profile.onvifPath.startsWith('/')
          ? profile.onvifPath
          : '/${profile.onvifPath}';
      final uri = Uri(
        scheme: 'http',
        host: profile.host.trim(),
        port: profile.port,
        path: normalizedPath,
      );
      final req = await _httpClient
          .postUrl(uri)
          .timeout(const Duration(milliseconds: 1400));
      req.headers.set(
        HttpHeaders.contentTypeHeader,
        'application/soap+xml; charset=utf-8; action="$soapAction"',
      );
      _applyBasicAuth(req, profile);
      req.write(bodyXml);
      final resp = await req.close().timeout(
        const Duration(milliseconds: 1400),
      );
      await resp.drain<void>();
      final ok = resp.statusCode >= 200 && resp.statusCode < 400;
      return PtzSendResult(
        ok: ok,
        detail: 'ONVIF ${resp.statusCode} ${soapAction.split('/').last}',
        error: ok ? null : 'ONVIF HTTP ${resp.statusCode}',
      );
    } catch (e) {
      return PtzSendResult(
        ok: false,
        detail: 'ONVIF Error',
        error: e.toString(),
      );
    }
  }

  void _applyBasicAuth(HttpClientRequest req, PtzCameraProfile profile) {
    if (profile.username.isEmpty && profile.password.isEmpty) return;
    final token = base64Encode(
      utf8.encode('${profile.username}:${profile.password}'),
    );
    req.headers.set(HttpHeaders.authorizationHeader, 'Basic $token');
  }

  @override
  Future<List<DiscoveredPtzCamera>> discoverCameras({
    void Function(double progress, String status)? onProgress,
    String? subnetHint,
  }) async {
    final results = <String, DiscoveredPtzCamera>{};

    // 1. ONVIF WS-Discovery multicast probe (239.255.255.250:3702)
    onProgress?.call(0.12, 'Memindai kamera ONVIF (WS-Discovery)...');
    try {
      await _netChannel.invokeMethod<bool>('setMulticastLock', <String, bool>{
        'enabled': true,
      });
    } catch (_) {}

    try {
      final onvifFound = await _runWsDiscovery();
      for (final cam in onvifFound) {
        results[cam.key] = cam;
      }
    } catch (_) {}

    try {
      await _netChannel.invokeMethod<bool>('setMulticastLock', <String, bool>{
        'enabled': false,
      });
    } catch (_) {}

    // 2. Concurrent VISCA TCP (port 5678) LAN probe
    final prefixes = await _resolveLocalSubnets(subnetHint: subnetHint);
    if (prefixes.isNotEmpty) {
      final totalHosts = prefixes.length * 254;
      int scanned = 0;
      for (final prefix in prefixes) {
        onProgress?.call(
          0.35 + (scanned / math.max(1, totalHosts)) * 0.6,
          'Memindai VISCA TCP (5678) di $prefix.1–254...',
        );
        const batchSize = 36;
        for (int start = 1; start <= 254; start += batchSize) {
          final end = math.min(254, start + batchSize - 1);
          final futures = <Future<void>>[];
          for (int hostOctet = start; hostOctet <= end; hostOctet++) {
            final ip = '$prefix.$hostOctet';
            futures.add(() async {
              try {
                final s = await Socket.connect(
                  ip,
                  5678,
                  timeout: const Duration(milliseconds: 220),
                );
                s.destroy();
                final cam = DiscoveredPtzCamera(
                  host: ip,
                  port: 5678,
                  protocol: PtzProtocolType.viscaTcp,
                  name: 'VISCA PTZ ($ip)',
                  discoveryMethod: 'VISCA TCP:5678',
                );
                results[cam.key] = cam;
              } catch (_) {}
            }());
          }
          await Future.wait<void>(futures);
          scanned += (end - start + 1);
          onProgress?.call(
            (0.35 + (scanned / math.max(1, totalHosts)) * 0.6).clamp(0.0, 0.96),
            'Memindai $prefix.$end (${results.length} kamera ditemukan)...',
          );
        }
      }
    }

    onProgress?.call(
      1.0,
      results.isEmpty
          ? 'Tidak ditemukan kamera PTZ otomatis — Anda bisa input IP manual.'
          : 'Ditemukan ${results.length} kamera PTZ di jaringan LAN.',
    );
    return results.values.toList();
  }

  Future<List<DiscoveredPtzCamera>> _runWsDiscovery() async {
    final found = <String, DiscoveredPtzCamera>{};
    RawDatagramSocket? sock;
    try {
      sock = await RawDatagramSocket.bind(InternetAddress.anyIPv4, 0);
      sock.broadcastEnabled = true;
      final uuid =
          'uuid:gostream-${DateTime.now().millisecondsSinceEpoch}-${math.Random().nextInt(99999)}';
      final probeXml =
          '<?xml version="1.0" encoding="UTF-8"?>'
          '<e:Envelope xmlns:e="http://www.w3.org/2003/05/soap-envelope" '
          'xmlns:w="http://schemas.xmlsoap.org/ws/2004/08/addressing" '
          'xmlns:d="http://schemas.xmlsoap.org/ws/2005/04/discovery" '
          'xmlns:dn="http://www.onvif.org/ver10/network/wsdl">'
          '<e:Header>'
          '<w:MessageID>$uuid</w:MessageID>'
          '<w:To e:mustUnderstand="true">urn:schemas-xmlsoap-org:ws:2005:04:discovery</w:To>'
          '<w:Action a:mustUnderstand="true" xmlns:a="http://schemas.xmlsoap.org/ws/2004/08/addressing">'
          'http://schemas.xmlsoap.org/ws/2005/04/discovery/Probe</w:Action>'
          '</e:Header>'
          '<e:Body><d:Probe><d:Types>dn:NetworkVideoTransmitter</d:Types></d:Probe></e:Body>'
          '</e:Envelope>';

      final sub = sock.listen((RawSocketEvent event) {
        if (event != RawSocketEvent.read) return;
        final dg = sock?.receive();
        if (dg == null) return;
        final body = utf8.decode(dg.data, allowMalformed: true);
        final xaddrMatch = RegExp(
          r'XAddrs[^>]*>([^<]+)<',
          caseSensitive: false,
        ).firstMatch(body);
        final ip = dg.address.address;
        int port = 80;
        String path = '/onvif/ptz_service';
        if (xaddrMatch != null) {
          final firstUrl = xaddrMatch
              .group(1)!
              .trim()
              .split(RegExp(r'\s+'))
              .first;
          final parsed = Uri.tryParse(firstUrl);
          if (parsed != null) {
            if (parsed.hasPort) port = parsed.port;
            if (parsed.path.isNotEmpty) path = parsed.path;
          }
        }
        final cam = DiscoveredPtzCamera(
          host: ip,
          port: port,
          protocol: PtzProtocolType.onvif,
          name: 'ONVIF PTZ ($ip)',
          discoveryMethod: 'ONVIF WS-Discovery',
          onvifPath: path,
        );
        found[cam.key] = cam;
      });

      final bytes = utf8.encode(probeXml);
      sock.send(bytes, InternetAddress('239.255.255.250'), 3702);
      await Future<void>.delayed(const Duration(milliseconds: 1100));
      await sub.cancel();
    } catch (_) {
      // Ignore multicast unavailability on restricted interfaces
    } finally {
      sock?.close();
    }
    return found.values.toList();
  }

  Future<List<String>> _resolveLocalSubnets({String? subnetHint}) async {
    final subnets = <String>{};
    if (subnetHint != null && subnetHint.trim().isNotEmpty) {
      final parts = subnetHint.trim().split('.');
      if (parts.length == 4) {
        subnets.add('${parts[0]}.${parts[1]}.${parts[2]}');
      }
    }
    try {
      final nativeIps = await _netChannel.invokeMethod<List<dynamic>>(
        'getLocalIpv4List',
      );
      if (nativeIps != null) {
        for (final dynamic item in nativeIps) {
          final parts = item.toString().split('.');
          if (parts.length == 4 && !item.toString().startsWith('127.')) {
            subnets.add('${parts[0]}.${parts[1]}.${parts[2]}');
          }
        }
      }
    } catch (_) {}

    if (subnets.isEmpty) {
      try {
        final ifaces = await NetworkInterface.list(
          type: InternetAddressType.IPv4,
          includeLoopback: false,
        );
        for (final iface in ifaces) {
          for (final addr in iface.addresses) {
            final parts = addr.address.split('.');
            if (parts.length == 4) {
              subnets.add('${parts[0]}.${parts[1]}.${parts[2]}');
            }
          }
        }
      } catch (_) {}
    }
    return subnets.take(2).toList();
  }

  @override
  void dispose() {
    _udpSocket?.close();
    _udpSocket = null;
    _httpClient.close(force: true);
  }
}
