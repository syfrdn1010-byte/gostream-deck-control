import 'dart:typed_data';

/// Official CRC-16/MODBUS calculation used by OSEE GoStream Deck packets.
/// Polynomial: 0x8005 (reflected: 0xA001), Initial value: 0xFFFF.
class Crc16Modbus {
  static int compute(Uint8List bytes, [int start = 0, int? end]) {
    final limit = end ?? bytes.length;
    int crc = 0xFFFF;
    for (int i = start; i < limit; i++) {
      crc ^= bytes[i] & 0xFF;
      for (int bit = 0; bit < 8; bit++) {
        if ((crc & 0x0001) != 0) {
          crc = ((crc >> 1) ^ 0xA001) & 0xFFFF;
        } else {
          crc = (crc >> 1) & 0xFFFF;
        }
      }
    }
    return crc & 0xFFFF;
  }

  static bool verifyPacket(Uint8List packet) {
    if (packet.length < 7) return false;
    final payloadEnd = packet.length - 2;
    final recvCrc = packet[payloadEnd] | (packet[payloadEnd + 1] << 8);
    final calcCrc = compute(packet, 0, payloadEnd);
    return recvCrc == calcCrc;
  }
}
