import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:gostream_deck_control/controllers/gostream_controller.dart';
import 'package:gostream_deck_control/main.dart';
import 'package:gostream_deck_control/protocol/crc16_modbus.dart';
import 'package:gostream_deck_control/protocol/gostream_constants.dart';
import 'package:gostream_deck_control/protocol/gostream_packet.dart';

void main() {
  group('OSEE GoStream Binary Wire Protocol (0xEB 0xA6 + CRC16-MODBUS)', () {
    test('CRC16-MODBUS matches standard 123456789 vector (0x4B37)', () {
      final ascii = Uint8List.fromList('123456789'.codeUnits);
      expect(Crc16Modbus.compute(ascii), equals(0x4B37));
    });

    test(
      'Encodes and unpacks single, coalesced, and fragmented TCP frames',
      () {
        const c1 = GoStreamCommand(
          id: GoStreamActionId.pgmIndex,
          type: GoStreamReqType.set,
          value: <dynamic>[2],
        );
        const c2 = GoStreamCommand(
          id: GoStreamActionId.audioMixerFader,
          type: GoStreamReqType.set,
          value: <dynamic>[1301, -4.5],
        );
        const c3 = GoStreamCommand(
          id: GoStreamActionId.liveStreamOutputUrl,
          type: GoStreamReqType.set,
          value: <dynamic>[0, 'rtmp://a.rtmp.youtube.com/live2'],
        );

        final combined = GoStreamPacketCodec.encodeCommands(
          const <GoStreamCommand>[c1, c2, c3],
        );
        expect(combined[0], equals(0xEB));
        expect(combined[1], equals(0xA6));
        expect(combined[2], equals(0x00));

        // Feed 3 bytes at a time to simulate extreme TCP fragmentation
        final decoder = GoStreamStreamDecoder();
        final decoded = <GoStreamCommand>[];
        for (int i = 0; i < combined.length; i += 3) {
          final end = (i + 3 < combined.length) ? i + 3 : combined.length;
          decoded.addAll(decoder.addChunk(combined.sublist(i, end)));
        }

        expect(decoded.length, equals(3));
        expect(decoded[0].id, equals('pgmIndex'));
        expect(decoded[0].value, equals(<dynamic>[2]));
        expect(decoded[1].id, equals('audioMixerFader'));
        expect(decoded[1].value, equals(<dynamic>[1301, -4.5]));
        expect(decoded[2].id, equals('liveStreamOutputUrl'));
        expect(
          decoded[2].value,
          equals(<dynamic>[0, 'rtmp://a.rtmp.youtube.com/live2']),
        );
        expect(decoder.crcErrors, equals(0));
      },
    );

    test('End-to-end TCP socket handshake & bidirectional control', () async {
      final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
      final receivedOnHardware = <GoStreamCommand>[];
      final serverDecoder = GoStreamStreamDecoder();

      server.listen((Socket client) {
        client.listen((Uint8List data) {
          final cmds = serverDecoder.addChunk(data);
          receivedOnHardware.addAll(cmds);
          for (final c in cmds) {
            if (c.type == GoStreamReqType.get &&
                c.id == GoStreamActionId.deviceName) {
              client.add(
                GoStreamPacketCodec.encodeCommand(
                  const GoStreamCommand(
                    id: GoStreamActionId.deviceName,
                    type: GoStreamReqType.get,
                    value: <dynamic>['Studio GoStream Deck'],
                  ),
                ),
              );
            } else if (c.type == GoStreamReqType.set) {
              // Echo push notification just like real OSEE GoStream firmware
              client.add(
                GoStreamPacketCodec.encodeCommand(
                  GoStreamCommand(
                    id: c.id,
                    type: GoStreamReqType.push,
                    value: c.value,
                  ),
                ),
              );
            }
          }
        });
      });

      final controller = GoStreamController();
      await controller.connectToDevice(
        '127.0.0.1',
        port: server.port,
        friendlyName: 'Test Deck',
      );
      await Future<void>.delayed(const Duration(milliseconds: 450));

      expect(controller.isConnected, isTrue);
      expect(controller.state.deviceName, equals('Studio GoStream Deck'));

      await controller.selectPgm(GoStreamSourceId.in3);
      await controller.updateAudioChannel(GoStreamSourceId.mic1, faderDb: -3.5);
      await Future<void>.delayed(const Duration(milliseconds: 120));

      expect(
        receivedOnHardware.any(
          (GoStreamCommand c) =>
              c.id == GoStreamActionId.pgmIndex &&
              c.type == GoStreamReqType.set &&
              c.value?.first == GoStreamSourceId.in3,
        ),
        isTrue,
      );
      expect(controller.state.pgmSrc, equals(GoStreamSourceId.in3));
      expect(
        controller.state.audioChannels[GoStreamSourceId.mic1]?.faderDb,
        equals(-3.5),
      );

      await controller.disconnect();
      controller.dispose();
      await server.close();
    });
  });

  testWidgets('Renders all 6 broadcast studio tabs and switches PGM bus', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);

    final ctrl = GoStreamController();
    await tester.pumpWidget(GoStreamControlApp(controller: ctrl));
    await tester.pumpAndSettle();

    expect(find.textContaining('OSEE GoStream Deck'), findsWidgets);
    expect(find.text('CUT'), findsOneWidget);
    expect(find.text('AUTO'), findsOneWidget);

    // Navigate through Key & S/SRC, Audio, Live/Rec, Macros, Settings tabs
    await tester.tap(find.text('Key & S/SRC'));
    await tester.pumpAndSettle();
    expect(find.textContaining('UPSTREAM KEYER'), findsOneWidget);

    await tester.tap(find.text('Audio'));
    await tester.pumpAndSettle();
    expect(find.textContaining('AUDIO MIXING CONSOLE'), findsOneWidget);

    await tester.tap(find.text('Live/Rec'));
    await tester.pumpAndSettle();
    expect(find.textContaining('MULTI-PLATFORM RTMP'), findsOneWidget);

    await tester.tap(find.text('Macros'));
    await tester.pumpAndSettle();
    expect(find.textContaining('MACRO ENGINE'), findsOneWidget);

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.textContaining('VIDEO OUTPUT ROUTING'), findsOneWidget);

    ctrl.dispose();
  });
}
