import 'dart:typed_data';

import '../models/ptz_models.dart';
import 'ptz_transport.dart';
import 'ptz_visca_codec.dart';

PtzTransport createPtzTransport() => _StubPtzTransport();

class _StubPtzTransport implements PtzTransport {
  @override
  Future<PtzSendResult> sendVisca(
    PtzCameraProfile profile,
    Uint8List viscaPayload,
  ) async {
    return PtzSendResult(
      ok: true,
      detail: 'WEB-STUB ${PtzProtocolCodec.toHex(viscaPayload)}',
    );
  }

  @override
  Future<PtzSendResult> sendHttpCgi(PtzCameraProfile profile, Uri uri) async {
    return PtzSendResult(ok: true, detail: 'WEB-STUB GET $uri');
  }

  @override
  Future<PtzSendResult> sendOnvifSoap(
    PtzCameraProfile profile, {
    required String soapAction,
    required String bodyXml,
  }) async {
    return PtzSendResult(ok: true, detail: 'WEB-STUB SOAP $soapAction');
  }

  @override
  Future<List<DiscoveredPtzCamera>> discoverCameras({
    void Function(double progress, String status)? onProgress,
    String? subnetHint,
  }) async {
    onProgress?.call(1.0, 'Discovery LAN hanya tersedia di Android/Native.');
    return const <DiscoveredPtzCamera>[];
  }

  @override
  void dispose() {}
}
