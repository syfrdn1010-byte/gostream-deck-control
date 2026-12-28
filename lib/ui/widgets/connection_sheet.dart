import 'package:material_ui/material_ui.dart';

import '../../controllers/gostream_controller.dart';
import '../../models/gostream_state.dart';
import '../../protocol/gostream_constants.dart';
import '../../protocol/gostream_transport.dart';
import '../theme/broadcast_theme.dart';

class ConnectionManagerSheet extends StatefulWidget {
  final GoStreamController controller;

  const ConnectionManagerSheet({super.key, required this.controller});

  @override
  State<ConnectionManagerSheet> createState() => _ConnectionManagerSheetState();
}

class _ConnectionManagerSheetState extends State<ConnectionManagerSheet> {
  late final TextEditingController _ipCtrl;
  late final TextEditingController _portCtrl;

  @override
  void initState() {
    super.initState();
    final initialIp = widget.controller.connectedAddress.startsWith('SIMULATOR')
        ? '192.168.1.80'
        : widget.controller.connectedAddress;
    _ipCtrl = TextEditingController(text: initialIp);
    _portCtrl = TextEditingController(
      text: widget.controller.connectedPort.toString(),
    );
  }

  @override
  void dispose() {
    _ipCtrl.dispose();
    _portCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (BuildContext context, _) {
        final ctrl = widget.controller;
        return DraggableScrollableSheet(
          initialChildSize: 0.84,
          minChildSize: 0.55,
          maxChildSize: 0.95,
          expand: false,
          builder: (BuildContext context, ScrollController scrollCtrl) {
            return Container(
              decoration: const BoxDecoration(
                color: BroadcastColors.bgPanel,
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
                border: Border(
                  top: BorderSide(color: BroadcastColors.border, width: 1.5),
                ),
              ),
              child: ListView(
                controller: scrollCtrl,
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
                children: <Widget>[
                  Center(
                    child: Container(
                      width: 44,
                      height: 4,
                      decoration: BoxDecoration(
                        color: BroadcastColors.border,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: <Widget>[
                      const Icon(
                        Icons.router_rounded,
                        color: BroadcastColors.accentCyan,
                      ),
                      const SizedBox(width: 10),
                      const Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'Koneksi Jaringan OSEE GoStream Deck',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              'Pastikan smartphone/tablet Android berada pada Wi-Fi / LAN yang sama dengan GoStream Deck (TCP 19010 & UDP Tally 19018/19019).',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: BroadcastColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Status Banner
                  _buildStatusBanner(ctrl),
                  if (ctrl.lastError != null) ...<Widget>[
                    const SizedBox(height: 10),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: BroadcastColors.pgmRedDark,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: BroadcastColors.pgmRed),
                      ),
                      child: Row(
                        children: <Widget>[
                          const Icon(
                            Icons.warning_amber_rounded,
                            color: BroadcastColors.pgmRed,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              ctrl.lastError!,
                              style: const TextStyle(fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 16),
                  // Manual IP Connection Card
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: BroadcastColors.bgCard,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: BroadcastColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const SectionHeader(
                          title: 'Koneksi IP Langsung (LAN / Wi-Fi)',
                          icon: Icons.lan_outlined,
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: <Widget>[
                            Expanded(
                              flex: 3,
                              child: TextField(
                                controller: _ipCtrl,
                                keyboardType: TextInputType.url,
                                decoration: InputDecoration(
                                  labelText: 'IP Address GoStream Deck',
                                  hintText: '192.168.1.80',
                                  isDense: true,
                                  filled: true,
                                  fillColor: BroadcastColors.bgDeep,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              flex: 1,
                              child: TextField(
                                controller: _portCtrl,
                                keyboardType: TextInputType.number,
                                decoration: InputDecoration(
                                  labelText: 'Port TCP',
                                  hintText: '19010',
                                  isDense: true,
                                  filled: true,
                                  fillColor: BroadcastColors.bgDeep,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 10,
                          runSpacing: 8,
                          children: <Widget>[
                            FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: BroadcastColors.pvwGreen,
                                foregroundColor: Colors.black,
                              ),
                              onPressed: () async {
                                final ip = _ipCtrl.text.trim();
                                final port =
                                    int.tryParse(_portCtrl.text.trim()) ??
                                    19010;
                                await ctrl.connectToDevice(ip, port: port);
                                if (context.mounted && ctrl.isConnected) {
                                  Navigator.of(context).pop();
                                }
                              },
                              icon: const Icon(Icons.link_rounded, size: 18),
                              label: const Text(
                                'Hubungkan ke GoStream',
                                style: TextStyle(fontWeight: FontWeight.w800),
                              ),
                            ),
                            if (ctrl.isConnected)
                              OutlinedButton.icon(
                                onPressed: () => ctrl.disconnect(),
                                icon: const Icon(
                                  Icons.link_off_rounded,
                                  size: 18,
                                ),
                                label: const Text('Putuskan'),
                              ),
                            if (ctrl.isConnected && !ctrl.isSimulator)
                              OutlinedButton.icon(
                                onPressed: () => ctrl.requestFullSync(),
                                icon: const Icon(Icons.sync_rounded, size: 18),
                                label: const Text('Force Sync State'),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 14),
                  // Auto Discovery Section
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: BroadcastColors.bgCard,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: BroadcastColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        SectionHeader(
                          title:
                              'Auto-Discovery Jaringan (mDNS + Subnet 19010)',
                          icon: Icons.radar_rounded,
                          trailing: FilledButton.tonalIcon(
                            onPressed: ctrl.isDiscovering
                                ? null
                                : () => ctrl.scanLocalNetwork(
                                    subnetHint: _ipCtrl.text.trim(),
                                  ),
                            icon: Icon(
                              ctrl.isDiscovering
                                  ? Icons.hourglass_top_rounded
                                  : Icons.wifi_find_rounded,
                              size: 16,
                            ),
                            label: Text(
                              ctrl.isDiscovering
                                  ? 'Memindai...'
                                  : 'Scan Jaringan',
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        if (ctrl.isDiscovering) ...<Widget>[
                          LinearProgressIndicator(
                            value: ctrl.discoveryProgress,
                            backgroundColor: BroadcastColors.bgDeep,
                            color: BroadcastColors.accentCyan,
                          ),
                          const SizedBox(height: 6),
                        ],
                        Text(
                          ctrl.discoveryStatus,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: BroadcastColors.textMuted,
                          ),
                        ),
                        if (ctrl.discoveredDevices.isNotEmpty) ...<Widget>[
                          const SizedBox(height: 10),
                          ...ctrl.discoveredDevices.map(
                            (DiscoveredGoStreamDevice dev) => Card(
                              color: BroadcastColors.bgDeep,
                              margin: const EdgeInsets.only(bottom: 8),
                              child: ListTile(
                                dense: true,
                                leading: const CircleAvatar(
                                  backgroundColor: BroadcastColors.pvwGreenDark,
                                  child: Icon(
                                    Icons.video_settings_rounded,
                                    color: BroadcastColors.pvwGreen,
                                    size: 18,
                                  ),
                                ),
                                title: Text(
                                  '${dev.name} (${dev.address}:${dev.port})',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                subtitle: Text(
                                  '${dev.modelLabel ?? "OSEE GoStream"} • ${dev.discoveryMethod}${dev.firmwareVersion != null ? " • FW ${dev.firmwareVersion}" : ""}${dev.latencyMs != null ? " • ${dev.latencyMs}ms" : ""}',
                                  style: const TextStyle(fontSize: 11),
                                ),
                                trailing: FilledButton(
                                  onPressed: () async {
                                    _ipCtrl.text = dev.address;
                                    _portCtrl.text = dev.port.toString();
                                    await ctrl.connectToDevice(
                                      dev.address,
                                      port: dev.port,
                                      friendlyName: dev.name,
                                    );
                                    if (context.mounted && ctrl.isConnected) {
                                      Navigator.of(context).pop();
                                    }
                                  },
                                  child: const Text('Connect'),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),

                  if (ctrl.savedDevices.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 14),
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: BroadcastColors.bgCard,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: BroadcastColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          const SectionHeader(
                            title: 'Riwayat Perangkat Tersimpan',
                            icon: Icons.history_rounded,
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: ctrl.savedDevices
                                .map(
                                  (SavedDeviceEntry s) => ActionChip(
                                    avatar: const Icon(
                                      Icons.dns_rounded,
                                      size: 15,
                                    ),
                                    label: Text(
                                      '${s.name} (${s.ip}:${s.port})',
                                    ),
                                    onPressed: () {
                                      _ipCtrl.text = s.ip;
                                      _portCtrl.text = s.port.toString();
                                    },
                                  ),
                                )
                                .toList(),
                          ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 14),
                  // Simulator Card (for offline rehearsal & instant testing)
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: BroadcastColors.bgCard,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: BroadcastColors.keyAmber.withValues(alpha: 0.5),
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const SectionHeader(
                          title: 'Mode Demo / Simulator Hardware Bawaan',
                          icon: Icons.memory_rounded,
                          accent: BroadcastColors.keyAmber,
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Uji seluruh tombol switcher, T-Bar, USK/DSK, SuperSource, Audio Mixer VU Meter, Auto-Switching, Macro, Streaming, Recording, dan paket CRC16 tanpa perangkat fisik.',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: BroadcastColors.textMuted,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 10,
                          runSpacing: 8,
                          children: <Widget>[
                            FilledButton.tonalIcon(
                              onPressed: () async {
                                await ctrl.startSimulator(
                                  simulatedModel: GoStreamModelType.deck,
                                );
                                if (context.mounted) {
                                  Navigator.of(context).pop();
                                }
                              },
                              icon: const Icon(
                                Icons.play_circle_outline,
                                size: 18,
                              ),
                              label: const Text(
                                'Simulasi GoStream Deck (4 HDMI)',
                              ),
                            ),
                            FilledButton.tonalIcon(
                              onPressed: () async {
                                await ctrl.startSimulator(
                                  simulatedModel: GoStreamModelType.duet8Iso,
                                );
                                if (context.mounted) {
                                  Navigator.of(context).pop();
                                }
                              },
                              icon: const Icon(
                                Icons.grid_view_rounded,
                                size: 18,
                              ),
                              label: const Text('Simulasi GoStream Duet 8 ISO'),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildStatusBanner(GoStreamController ctrl) {
    Color badgeColor;
    String statusText;
    switch (ctrl.phase) {
      case GoStreamConnectionPhase.connected:
        badgeColor = BroadcastColors.pvwGreen;
        statusText =
            'TERHUBUNG • ${ctrl.state.deviceName} (${ctrl.connectedAddress}:${ctrl.connectedPort}) • FW ${ctrl.state.fwVersion}';
        break;
      case GoStreamConnectionPhase.syncing:
        badgeColor = BroadcastColors.accentCyan;
        statusText =
            'SINKRONISASI STATE... (${ctrl.connectedAddress}:${ctrl.connectedPort})';
        break;
      case GoStreamConnectionPhase.connecting:
        badgeColor = BroadcastColors.accentCyan;
        statusText =
            'MENGHUBUNGKAN KE ${ctrl.connectedAddress}:${ctrl.connectedPort}...';
        break;
      case GoStreamConnectionPhase.simulator:
        badgeColor = BroadcastColors.keyAmber;
        statusText =
            'SIMULATOR AKTIF • ${ctrl.state.deviceModel.displayName} (100% Protokol CRC16)';
        break;
      case GoStreamConnectionPhase.error:
        badgeColor = BroadcastColors.pgmRed;
        statusText = 'GAGAL TERHUBUNG • Periksa IP atau jaringan Wi-Fi/LAN';
        break;
      case GoStreamConnectionPhase.disconnected:
        badgeColor = BroadcastColors.textMuted;
        statusText =
            'BELUM TERHUBUNG • Pilih Scan Jaringan, Input IP, atau Simulator';
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: BroadcastColors.bgDeep,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: badgeColor.withValues(alpha: 0.7)),
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: badgeColor,
              shape: BoxShape.circle,
              boxShadow: <BoxShadow>[
                BoxShadow(color: badgeColor, blurRadius: 6),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              statusText,
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: badgeColor,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
