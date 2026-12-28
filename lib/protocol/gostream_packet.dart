import 'dart:convert';
import 'dart:typed_data';

import 'crc16_modbus.dart';

/// Request/response types used by OSEE GoStream wire protocol.
class GoStreamReqType {
  static const String get = 'get';
  static const String set = 'set';
  static const String push = 'pus';
  static const String res = 'res';
}

/// Single JSON command carried inside a GoStream binary frame.
class GoStreamCommand {
  final String id;
  final String type;
  final List<dynamic>? value;

  const GoStreamCommand({required this.id, required this.type, this.value});

  factory GoStreamCommand.fromJson(Map<String, dynamic> json) {
    final rawVal = json['value'];
    List<dynamic>? parsedVal;
    if (rawVal is List) {
      parsedVal = List<dynamic>.from(rawVal);
    } else if (rawVal != null) {
      parsedVal = <dynamic>[rawVal];
    }
    return GoStreamCommand(
      id: (json['id'] ?? '').toString(),
      type: (json['type'] ?? GoStreamReqType.push).toString(),
      value: parsedVal,
    );
  }

  Map<String, dynamic> toJson() {
    final map = <String, dynamic>{'id': id, 'type': type};
    if (value != null) {
      map['value'] = value;
    }
    return map;
  }

  String toJsonString() => jsonEncode(toJson());

  @override
  String toString() => toJsonString();
}

/// Binary packet framing for OSEE GoStream TCP port 19010:
/// [0]     = 0xEB (HEAD1)
/// [1]     = 0xA6 (HEAD2)
/// [2]     = 0x00 (ProType)
/// [3..4]  = uint16 LE (payload_utf8.length + 2)
/// [5..N]  = UTF-8 JSON string {"id":"...","type":"...","value":[...]}
/// [N+1..N+2] = uint16 LE CRC-16/MODBUS of bytes [0..N]
class GoStreamPacketCodec {
  static const int head1 = 0xEB;
  static const int head2 = 0xA6;
  static const int proType = 0x00;
  static const int headerSize = 5;
  static const int defaultTcpPort = 19010;
  static const int tallyUdpSendPort = 19018;
  static const int tallyUdpReadPort = 19019;

  static Uint8List encodeCommand(GoStreamCommand cmd) {
    final jsonBytes = Uint8List.fromList(utf8.encode(cmd.toJsonString()));
    return packPayload(jsonBytes);
  }

  static Uint8List encodeCommands(List<GoStreamCommand> commands) {
    final builder = BytesBuilder(copy: false);
    for (final cmd in commands) {
      builder.add(encodeCommand(cmd));
    }
    return builder.toBytes();
  }

  static Uint8List packPayload(Uint8List data) {
    final packetLen = data.length + 7;
    final packet = Uint8List(packetLen);
    final bd = ByteData.sublistView(packet);

    packet[0] = head1;
    packet[1] = head2;
    packet[2] = proType;
    bd.setUint16(3, packetLen - headerSize, Endian.little);
    packet.setRange(5, 5 + data.length, data);

    final crc = Crc16Modbus.compute(packet, 0, packetLen - 2);
    bd.setUint16(packetLen - 2, crc, Endian.little);
    return packet;
  }

  static GoStreamCommand unpackSingleFrame(Uint8List frame) {
    if (frame.length < 7) {
      throw const FormatException('GoStream frame too short');
    }
    if (frame[0] != head1 || frame[1] != head2) {
      throw const FormatException('Invalid GoStream frame header');
    }
    final bd = ByteData.sublistView(frame);
    final declaredLen = bd.getUint16(3, Endian.little);
    if (declaredLen != frame.length - headerSize) {
      throw FormatException(
        'GoStream length mismatch: declared=$declaredLen actual=${frame.length - headerSize}',
      );
    }
    if (!Crc16Modbus.verifyPacket(frame)) {
      throw const FormatException('GoStream CRC16-MODBUS mismatch');
    }
    final jsonSlice = frame.sublist(5, frame.length - 2);
    final decoded = jsonDecode(utf8.decode(jsonSlice, allowMalformed: true));
    if (decoded is Map<String, dynamic>) {
      return GoStreamCommand.fromJson(decoded);
    }
    throw const FormatException('Invalid GoStream JSON payload');
  }
}

/// Stateful stream decoder that safely handles both coalesced packets
/// (multiple GoStream frames inside a single TCP chunk) and fragmented packets
/// (one GoStream frame split across multiple TCP chunks).
class GoStreamStreamDecoder {
  final List<int> _buffer = <int>[];
  int crcErrors = 0;
  int framesDecoded = 0;

  void reset() {
    _buffer.clear();
  }

  List<GoStreamCommand> addChunk(Uint8List chunk) {
    if (chunk.isEmpty) return const <GoStreamCommand>[];
    _buffer.addAll(chunk);
    final out = <GoStreamCommand>[];

    while (_buffer.length >= GoStreamPacketCodec.headerSize) {
      // Locate 0xEB 0xA6 header sync bytes
      int headIdx = -1;
      for (int i = 0; i <= _buffer.length - 2; i++) {
        if (_buffer[i] == GoStreamPacketCodec.head1 &&
            _buffer[i + 1] == GoStreamPacketCodec.head2) {
          headIdx = i;
          break;
        }
      }

      if (headIdx < 0) {
        // Keep trailing 0xEB byte in case next chunk starts with 0xA6
        if (_buffer.isNotEmpty && _buffer.last == GoStreamPacketCodec.head1) {
          _buffer
            ..clear()
            ..add(GoStreamPacketCodec.head1);
        } else {
          _buffer.clear();
        }
        break;
      }

      if (headIdx > 0) {
        _buffer.removeRange(0, headIdx);
      }

      if (_buffer.length < GoStreamPacketCodec.headerSize) {
        break;
      }

      final bodyAndCrcLen = _buffer[3] | (_buffer[4] << 8);
      // Guard against corrupted huge length > 64 KB
      if (bodyAndCrcLen < 2 || bodyAndCrcLen > 65535) {
        _buffer.removeAt(0);
        continue;
      }

      final totalFrameLen = GoStreamPacketCodec.headerSize + bodyAndCrcLen;
      if (_buffer.length < totalFrameLen) {
        // Wait for remaining bytes in subsequent TCP chunk
        break;
      }

      final frameBytes = Uint8List.fromList(_buffer.sublist(0, totalFrameLen));
      _buffer.removeRange(0, totalFrameLen);

      try {
        final cmd = GoStreamPacketCodec.unpackSingleFrame(frameBytes);
        framesDecoded++;
        out.add(cmd);
      } catch (_) {
        crcErrors++;
      }
    }

    return out;
  }
}
