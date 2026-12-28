import 'dart:convert';

import 'package:material_ui/material_ui.dart';

import '../../controllers/gostream_controller.dart';
import '../../models/gostream_state.dart';
import '../../protocol/gostream_constants.dart';
import '../../protocol/gostream_packet.dart';
import '../../protocol/gostream_transport.dart';
import '../theme/broadcast_theme.dart';

class SettingsTallyTab extends StatefulWidget {
  final GoStreamController controller;
  final VoidCallback onOpenFullscreenTally;

  const SettingsTallyTab({
    super.key,
    required this.controller,
    required this.onOpenFullscreenTally,
  });

  @override
  State<SettingsTallyTab> createState() => _SettingsTallyTabState();
}

class _SettingsTallyTabState extends State<SettingsTallyTab> {
  int _tallyCameraId = GoStreamSourceId.in1;
  late final TextEditingController _devNameCtrl;
  late final TextEditingController _ndiNameCtrl;
  late final TextEditingController _ndiAddrCtrl;
  late final TextEditingController _rawIdCtrl;
  late final TextEditingController _rawValCtrl;
  String _rawReqType = GoStreamReqType.set;

  @override
  void initState() {
    super.initState();
    final s = widget.controller.state;
    _devNameCtrl = TextEditingController(text: s.deviceName);
    _ndiNameCtrl = TextEditingController(text: s.ndiSourceName);
    _ndiAddrCtrl = TextEditingController(text: s.ndiSourceAddress);
    _rawIdCtrl = TextEditingController(text: 'pgmIndex');
    _rawValCtrl = TextEditingController(text: '[1]');
  }

  @override
  void dispose() {
    _devNameCtrl.dispose();
    _ndiNameCtrl.dispose();
    _ndiAddrCtrl.dispose();
    _rawIdCtrl.dispose();
    _rawValCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = widget.controller;
    final s = ctrl.state;

    final outAssignableSources = <int>[
      GoStreamSourceId.multiview,
      GoStreamSourceId.pgm,
      GoStreamSourceId.pvw,
      ...s.inputSources,
    ];

    final isTallyPgm = s.tallyPgmSources.contains(_tallyCameraId);
    final isTallyPvw =
        !isTallyPgm && s.tallyPvwSources.contains(_tallyCameraId);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // 1. Camera Operator Tally Monitor Card (TCP + UDP 19018/19019)
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: isTallyPgm
                  ? BroadcastColors.pgmRedDark
                  : (isTallyPvw
                        ? BroadcastColors.pvwGreenDark
                        : BroadcastColors.bgPanel),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isTallyPgm
                    ? BroadcastColors.pgmRed
                    : (isTallyPvw
                          ? BroadcastColors.pvwGreen
                          : BroadcastColors.border),
                width: 2,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                SectionHeader(
                  title: 'Wireless Camera Tally Light (TCP + UDP 19018/19019)',
                  icon: Icons.lightbulb_rounded,
                  accent: isTallyPgm
                      ? BroadcastColors.pgmRed
                      : BroadcastColors.pvwGreen,
                  trailing: FilledButton.icon(
                    onPressed: widget.onOpenFullscreenTally,
                    icon: const Icon(Icons.fullscreen_rounded, size: 18),
                    label: const Text('Mode Layar Penuh Kameramen'),
                  ),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    ...[
                      GoStreamSourceId.in1,
                      GoStreamSourceId.in2,
                      GoStreamSourceId.in3,
                      GoStreamSourceId.in4,
                      GoStreamSourceId.aux1,
                      GoStreamSourceId.mp1,
                    ].map((int id) {
                      return ChoiceChip(
                        label: Text(
                          GoStreamSourceId.shortLabel(id, s.customSourceNames),
                        ),
                        selected: _tallyCameraId == id,
                        onSelected: (_) => setState(() => _tallyCameraId = id),
                      );
                    }),
                    const SizedBox(width: 12),
                    Text(
                      isTallyPgm
                          ? 'STATUS: ON AIR (LIVE PROGRAM)'
                          : (isTallyPvw
                                ? 'STATUS: PREVIEW (STANDBY)'
                                : 'STATUS: SAFE / IDLE'),
                      style: TextStyle(
                        fontWeight: FontWeight.w900,
                        color: isTallyPgm
                            ? BroadcastColors.pgmRed
                            : (isTallyPvw
                                  ? BroadcastColors.pvwGreen
                                  : BroadcastColors.textMuted),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),
          // 2. Output Routing Matrix (HDMI 1, HDMI 2, USB-C UVC Webcam, AUX) & Video Format
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: BroadcastColors.bgPanel,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: BroadcastColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const SectionHeader(
                  title: 'Video Output Routing, Format & Multiview',
                  icon: Icons.settings_input_hdmi_rounded,
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 14,
                  runSpacing: 12,
                  children: <Widget>[
                    _routingDropdownCard(
                      title: 'HDMI OUT 1',
                      portId: GoStreamSourceId.hdmiOut1,
                      currentSource:
                          s.videoOutRouting[GoStreamSourceId.hdmiOut1] ??
                          GoStreamSourceId.multiview,
                      choices: outAssignableSources,
                      onChanged: (int v) => ctrl.setVideoOutputRouting(
                        GoStreamSourceId.hdmiOut1,
                        v,
                      ),
                    ),
                    _routingDropdownCard(
                      title: 'HDMI OUT 2',
                      portId: GoStreamSourceId.hdmiOut2,
                      currentSource:
                          s.videoOutRouting[GoStreamSourceId.hdmiOut2] ??
                          GoStreamSourceId.pgm,
                      choices: outAssignableSources,
                      onChanged: (int v) => ctrl.setVideoOutputRouting(
                        GoStreamSourceId.hdmiOut2,
                        v,
                      ),
                    ),
                    _routingDropdownCard(
                      title: 'USB-C WEBCAM (UVC)',
                      portId: GoStreamSourceId.usbOut,
                      currentSource:
                          s.videoOutRouting[GoStreamSourceId.usbOut] ??
                          GoStreamSourceId.pgm,
                      choices: outAssignableSources,
                      onChanged: (int v) => ctrl.setVideoOutputRouting(
                        GoStreamSourceId.usbOut,
                        v,
                      ),
                    ),
                    _routingDropdownCard(
                      title: 'AUX BUS SOURCE',
                      portId: GoStreamSourceId.aux1,
                      currentSource:
                          s.videoOutRouting[GoStreamSourceId.aux1] ??
                          GoStreamSourceId.in1,
                      choices: outAssignableSources,
                      onChanged: (int v) =>
                          ctrl.setVideoOutputRouting(GoStreamSourceId.aux1, v),
                    ),
                  ],
                ),
                const Divider(height: 22),
                Wrap(
                  spacing: 16,
                  runSpacing: 12,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    SizedBox(
                      width: 240,
                      child: DropdownButtonFormField<String>(
                        initialValue: s.outFormatRange.contains(s.outFormat)
                            ? s.outFormat
                            : s.outFormatRange.first,
                        isExpanded: true,
                        isDense: true,
                        decoration: const InputDecoration(
                          labelText:
                              'System Output Format (Landscape/Vertical)',
                        ),
                        items: s.outFormatRange
                            .map(
                              (String fmt) => DropdownMenuItem<String>(
                                value: fmt,
                                child: Text(fmt),
                              ),
                            )
                            .toList(),
                        onChanged: (String? fmt) {
                          if (fmt != null) {
                            ctrl.updateSystemSettings(outFormat: fmt);
                          }
                        },
                      ),
                    ),
                    SegmentedButton<int>(
                      segments: const <ButtonSegment<int>>[
                        ButtonSegment<int>(
                          value: 0,
                          label: Text('M/V: PVW Left • PGM Right'),
                        ),
                        ButtonSegment<int>(
                          value: 1,
                          label: Text('M/V: PGM Left • PVW Right'),
                        ),
                      ],
                      selected: <int>{s.multiviewLayout},
                      onSelectionChanged: (Set<int> v) =>
                          ctrl.updateSystemSettings(multiviewLayout: v.first),
                    ),
                    FilterChip(
                      label: const Text('Multiview Audio Meters'),
                      selected: s.multiviewMetersEnabled,
                      onSelected: (bool v) =>
                          ctrl.updateSystemSettings(mvMeters: v),
                    ),
                    FilterChip(
                      label: const Text('Safe Area Marker'),
                      selected: s.multiviewSafeMarker,
                      onSelected: (bool v) =>
                          ctrl.updateSystemSettings(mvMarker: v),
                    ),
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),
          // 3. Input/Output Color Space, Custom UMD Source Labels, NDI|HX & Device Info
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: BroadcastColors.bgPanel,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: BroadcastColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const SectionHeader(
                  title: 'Color Space, Custom UMD Labels, NDI|HX & Device',
                  icon: Icons.display_settings_rounded,
                  accent: BroadcastColors.keyAmber,
                ),
                const SizedBox(height: 12),
                // Custom UMD Input Names
                const Text(
                  'Custom UMD Input Labels (Sinkron ke Multiview GoStream & Tombol Android):',
                  style: TextStyle(
                    fontSize: 12,
                    color: BroadcastColors.textMuted,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children:
                      <int>[
                        GoStreamSourceId.in1,
                        GoStreamSourceId.in2,
                        GoStreamSourceId.in3,
                        GoStreamSourceId.in4,
                        GoStreamSourceId.aux1,
                        GoStreamSourceId.multiSource,
                      ].map((int srcId) {
                        return ActionChip(
                          avatar: const Icon(Icons.edit_rounded, size: 14),
                          label: Text(
                            '${GoStreamSourceId.shortLabel(srcId)}: "${GoStreamSourceId.shortLabel(srcId, s.customSourceNames)}"',
                          ),
                          onPressed: () =>
                              _editUmdLabelDialog(context, srcId, s),
                        );
                      }).toList(),
                ),
                const Divider(height: 22),

                // Input Color Space selectors
                Wrap(
                  spacing: 12,
                  runSpacing: 10,
                  children:
                      <int>[
                        GoStreamSourceId.in1,
                        GoStreamSourceId.in2,
                        GoStreamSourceId.in3,
                        GoStreamSourceId.in4,
                      ].map((int inId) {
                        final cur = s.inputColorSpaces[inId] ?? 'Auto';
                        return SizedBox(
                          width: 170,
                          child: DropdownButtonFormField<String>(
                            initialValue: s.colorSpaceRange.contains(cur)
                                ? cur
                                : 'Auto',
                            isExpanded: true,
                            isDense: true,
                            decoration: InputDecoration(
                              labelText: 'IN $inId Color Space',
                            ),
                            items: s.colorSpaceRange
                                .map(
                                  (String c) => DropdownMenuItem<String>(
                                    value: c,
                                    child: Text(
                                      c,
                                      style: const TextStyle(fontSize: 12),
                                    ),
                                  ),
                                )
                                .toList(),
                            onChanged: (String? c) {
                              if (c != null) {
                                ctrl.setPortColorSpace(
                                  inId,
                                  c,
                                  isOutput: false,
                                );
                              }
                            },
                          ),
                        );
                      }).toList(),
                ),

                const Divider(height: 22),
                // NDI|HX Source Connect & Device Rename
                Row(
                  children: <Widget>[
                    Expanded(
                      child: TextField(
                        controller: _ndiNameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'NDI|HX Source Name',
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _ndiAddrCtrl,
                        decoration: const InputDecoration(
                          labelText: 'NDI IP:Port',
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    FilledButton.tonal(
                      onPressed: () => ctrl.connectNdiSource(
                        _ndiNameCtrl.text.trim(),
                        _ndiAddrCtrl.text.trim(),
                      ),
                      child: const Text('Connect NDI'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: TextField(
                        controller: _devNameCtrl,
                        decoration: InputDecoration(
                          labelText:
                              'Device Name (${s.deviceModel.displayName} • FW ${s.fwVersion} • ID ${s.deviceId})',
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    FilledButton.tonal(
                      onPressed: () => ctrl.updateSystemSettings(
                        deviceName: _devNameCtrl.text.trim(),
                      ),
                      child: const Text('Set Name'),
                    ),
                  ],
                ),
                BroadcastSwitchTile(
                  title: const Text(
                    'Keep Android Screen Awake During Live Production',
                  ),
                  value: ctrl.keepScreenOn,
                  onChanged: (bool v) => ctrl.toggleKeepScreenOn(v),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),
          // 4. Live GoStream Binary Protocol Packet Monitor & Custom Command Console
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: BroadcastColors.bgPanel,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: BroadcastColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                SectionHeader(
                  title: 'Live GoStream Protocol Console (0xEB 0xA6 + JSON + CRC16-MODBUS)',
                  icon: Icons.terminal_rounded,
                  trailing: TextButton(
                    onPressed: ctrl.clearPacketLogs,
                    child: const Text('Clear Log'),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: <Widget>[
                    DropdownButton<String>(
                      value: _rawReqType,
                      items:
                          const <String>[
                                GoStreamReqType.set,
                                GoStreamReqType.get,
                              ]
                              .map(
                                (String t) => DropdownMenuItem<String>(
                                  value: t,
                                  child: Text(t.toUpperCase()),
                                ),
                              )
                              .toList(),
                      onChanged: (String? t) {
                        if (t != null) setState(() => _rawReqType = t);
                      },
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _rawIdCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Action ID (e.g. pgmIndex, ftb)',
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: TextField(
                        controller: _rawValCtrl,
                        decoration: const InputDecoration(
                          labelText: 'JSON Value Array (e.g. [2])',
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: () {
                        List<dynamic>? parsed;
                        final txt = _rawValCtrl.text.trim();
                        if (txt.isNotEmpty) {
                          try {
                            final dec = jsonDecode(txt);
                            parsed = dec is List ? dec : <dynamic>[dec];
                          } catch (_) {
                            parsed = <dynamic>[txt];
                          }
                        }
                        ctrl.sendRawCustomCommand(
                          _rawIdCtrl.text.trim(),
                          _rawReqType,
                          parsed,
                        );
                      },
                      child: const Text('Send'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Container(
                  height: 170,
                  width: double.infinity,
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: BroadcastColors.bgDeep,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: BroadcastColors.border),
                  ),
                  child: ctrl.packetLogs.isEmpty
                      ? const Center(
                          child: Text(
                            'Belum ada lalu lintas paket. Tekan tombol switcher atau aktifkan Simulator.',
                            style: TextStyle(
                              fontSize: 11.5,
                              color: BroadcastColors.textMuted,
                            ),
                          ),
                        )
                      : ListView.builder(
                          itemCount: ctrl.packetLogs.length,
                          itemBuilder: (BuildContext context, int i) {
                            final PacketLogEntry log = ctrl.packetLogs[i];
                            final dir = log.outgoing ? 'TX →' : 'RX ←';
                            final col = log.outgoing
                                ? BroadcastColors.accentCyan
                                : BroadcastColors.pvwGreen;
                            final ts =
                                '${log.timestamp.hour.toString().padLeft(2, "0")}:${log.timestamp.minute.toString().padLeft(2, "0")}:${log.timestamp.second.toString().padLeft(2, "0")}';
                            return Padding(
                              padding: const EdgeInsets.symmetric(
                                vertical: 1.5,
                              ),
                              child: Text(
                                '[$ts] [${log.transport}] $dir ${log.command.toJsonString()}',
                                style: TextStyle(
                                  fontFamily: 'monospace',
                                  fontSize: 11,
                                  color: col,
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _routingDropdownCard({
    required String title,
    required int portId,
    required int currentSource,
    required List<int> choices,
    required ValueChanged<int> onChanged,
  }) {
    final safeVal = choices.contains(currentSource)
        ? currentSource
        : choices.first;
    return SizedBox(
      width: 210,
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: BroadcastColors.bgCard,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: BroadcastColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              title,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: BroadcastColors.accentCyan,
              ),
            ),
            const SizedBox(height: 6),
            DropdownButtonFormField<int>(
              initialValue: safeVal,
              isExpanded: true,
              isDense: true,
              items: choices
                  .toSet()
                  .map(
                    (int id) => DropdownMenuItem<int>(
                      value: id,
                      child: Text(
                        GoStreamSourceId.shortLabel(id),
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (int? v) {
                if (v != null) onChanged(v);
              },
            ),
          ],
        ),
      ),
    );
  }

  void _editUmdLabelDialog(
    BuildContext context,
    int sourceId,
    GoStreamState s,
  ) {
    final txtCtrl = TextEditingController(
      text:
          s.customSourceNames[sourceId] ??
          GoStreamSourceId.shortLabel(sourceId),
    );
    showDialog<void>(
      context: context,
      builder: (BuildContext ctx) {
        return AlertDialog(
          backgroundColor: BroadcastColors.bgPanel,
          title: Text('UMD Label • ${GoStreamSourceId.fullLabel(sourceId)}'),
          content: TextField(
            controller: txtCtrl,
            maxLength: 12,
            decoration: const InputDecoration(
              labelText: 'Nama Kamera / Input (maks 12 karakter)',
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () {
                widget.controller.setCustomUmdSourceName(sourceId, '');
                Navigator.of(ctx).pop();
              },
              child: const Text('Reset Default'),
            ),
            FilledButton(
              onPressed: () {
                widget.controller.setCustomUmdSourceName(
                  sourceId,
                  txtCtrl.text,
                );
                Navigator.of(ctx).pop();
              },
              child: const Text('Simpan'),
            ),
          ],
        );
      },
    );
  }
}

/// Dedicated Full-Screen Camera Operator Tally Screen so any extra Android
/// phone on the same Wi-Fi can mount on a camera tripod as a wireless Tally Lamp!
class FullscreenTallyPage extends StatefulWidget {
  final GoStreamController controller;

  const FullscreenTallyPage({super.key, required this.controller});

  @override
  State<FullscreenTallyPage> createState() => _FullscreenTallyPageState();
}

class _FullscreenTallyPageState extends State<FullscreenTallyPage> {
  int _selectedSource = GoStreamSourceId.in1;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (BuildContext context, _) {
        final s = widget.controller.state;
        final isPgm = s.tallyPgmSources.contains(_selectedSource);
        final isPvw = !isPgm && s.tallyPvwSources.contains(_selectedSource);

        final bg = isPgm
            ? const Color(0xFFD90429)
            : (isPvw ? const Color(0xFF06A755) : const Color(0xFF10141C));
        final statusLabel = isPgm ? 'ON AIR' : (isPvw ? 'PREVIEW' : 'STANDBY');

        return Scaffold(
          backgroundColor: bg,
          body: SafeArea(
            child: Stack(
              children: <Widget>[
                Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Text(
                        GoStreamSourceId.shortLabel(
                          _selectedSource,
                          s.customSourceNames,
                        ),
                        style: const TextStyle(
                          fontSize: 82,
                          fontWeight: FontWeight.w900,
                          color: Colors.white,
                          letterSpacing: 2,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 24,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black38,
                          borderRadius: BorderRadius.circular(30),
                        ),
                        child: Text(
                          statusLabel,
                          style: const TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 4,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  top: 12,
                  left: 12,
                  right: 12,
                  child: Row(
                    children: <Widget>[
                      IconButton.filledTonal(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.arrow_back_rounded),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children:
                                <int>[
                                  GoStreamSourceId.in1,
                                  GoStreamSourceId.in2,
                                  GoStreamSourceId.in3,
                                  GoStreamSourceId.in4,
                                  GoStreamSourceId.aux1,
                                  GoStreamSourceId.multiSource,
                                ].map((int id) {
                                  return Padding(
                                    padding: const EdgeInsets.only(right: 8),
                                    child: ChoiceChip(
                                      label: Text(
                                        GoStreamSourceId.shortLabel(
                                          id,
                                          s.customSourceNames,
                                        ),
                                      ),
                                      selected: _selectedSource == id,
                                      onSelected: (_) =>
                                          setState(() => _selectedSource = id),
                                    ),
                                  );
                                }).toList(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
