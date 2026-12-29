import 'dart:typed_data';

import '../models/ptz_models.dart';
import 'ptz_transport_stub.dart' if (dart.library.io) 'ptz_transport_io.dart';

class PtzSendResult {
  final bool ok;
  final String detail;
  final String? error;

  const PtzSendResult({required this.ok, required this.detail, this.error});
}

abstract class PtzTransport {
  factory PtzTransport() => createPtzTransport();

  Future<PtzSendResult> sendVisca(
    PtzCameraProfile profile,
    Uint8List viscaPayload,
  );

  Future<PtzSendResult> sendHttpCgi(PtzCameraProfile profile, Uri uri);

  Future<PtzSendResult> sendOnvifSoap(
    PtzCameraProfile profile, {
    required String soapAction,
    required String bodyXml,
  });

  /// Discovers LAN PTZ cameras via ONVIF WS-Discovery (UDP 239.255.255.250:3702)
  /// and concurrent VISCA TCP (port 5678) subnet scanning.
  Future<List<DiscoveredPtzCamera>> discoverCameras({
    void Function(double progress, String status)? onProgress,
    String? subnetHint,
  });

  void dispose();
}
