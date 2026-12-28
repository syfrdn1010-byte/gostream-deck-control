import 'package:material_ui/material_ui.dart';

import '../../controllers/gostream_controller.dart';
import '../../models/gostream_state.dart';
import '../theme/broadcast_theme.dart';

class MacrosTab extends StatefulWidget {
  final GoStreamController controller;

  const MacrosTab({super.key, required this.controller});

  @override
  State<MacrosTab> createState() => _MacrosTabState();
}

class _MacrosTabState extends State<MacrosTab> {
  bool _onlyConfigured = false;
  int _sleepMs = 1000;

  @override
  Widget build(BuildContext context) {
    final s = widget.controller.state;
    final ctrl = widget.controller;
    final recordingIdx = s.activeRecordingMacroIndex;
    final visibleMacros = _onlyConfigured
        ? s.macros.where((MacroSlotState m) => m.used).toList()
        : s.macros;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // Macro Transport & Recorder Bar
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: BroadcastColors.bgPanel,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: recordingIdx != null
                    ? BroadcastColors.pgmRed
                    : BroadcastColors.border,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                SectionHeader(
                  title: recordingIdx != null
                      ? 'MEREKAM MACRO #${recordingIdx + 1} (Semua aksi switcher direkam otomatis!)'
                      : 'Macro Engine (100 Slots • Run, Record, Sleep Delay & Edit)',
                  icon: Icons.bolt_rounded,
                  accent: recordingIdx != null
                      ? BroadcastColors.pgmRed
                      : BroadcastColors.keyAmber,
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    if (recordingIdx == null)
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: BroadcastColors.pgmRed,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () => _openNewMacroRecordDialog(context),
                        icon: const Icon(
                          Icons.fiber_manual_record_rounded,
                          size: 18,
                        ),
                        label: const Text('Rekam Macro Baru'),
                      )
                    else ...<Widget>[
                      FilledButton.icon(
                        style: FilledButton.styleFrom(
                          backgroundColor: BroadcastColors.pgmRed,
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () => ctrl.stopMacroRecord(),
                        icon: const Icon(Icons.stop_circle_rounded, size: 18),
                        label: Text(
                          'Stop Record (#${recordingIdx + 1})',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                      DropdownButton<int>(
                        value: _sleepMs,
                        items: const <int>[100, 250, 500, 1000, 2000, 5000]
                            .map(
                              (int ms) => DropdownMenuItem<int>(
                                value: ms,
                                child: Text('Delay ${ms}ms'),
                              ),
                            )
                            .toList(),
                        onChanged: (int? v) {
                          if (v != null) setState(() => _sleepMs = v);
                        },
                      ),
                      OutlinedButton.icon(
                        onPressed: () => ctrl.addMacroSleep(_sleepMs),
                        icon: const Icon(Icons.timer_outlined, size: 18),
                        label: const Text('+ Tambah Jeda (Sleep)'),
                      ),
                    ],
                    OutlinedButton.icon(
                      onPressed: () => ctrl.stopMacroRun(),
                      icon: const Icon(Icons.stop_rounded, size: 18),
                      label: const Text('Stop Running Macro'),
                    ),
                    FilterChip(
                      label: Text(
                        'Hanya Macro Terisi (${s.macros.where((MacroSlotState m) => m.used).length}/100)',
                      ),
                      selected: _onlyConfigured,
                      onSelected: (bool v) =>
                          setState(() => _onlyConfigured = v),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                const Text(
                  'Tip: Ketuk tombol Macro untuk langsung menjalankan (Run). Tekan-tahan (Long Press) slot mana pun untuk merekam ulang, mengubah nama, atau menghapus Macro.',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: BroadcastColors.textMuted,
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),
          // 100-Slot Macro Grid
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: BroadcastColors.bgPanel,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: BroadcastColors.border),
            ),
            child: LayoutBuilder(
              builder: (BuildContext context, BoxConstraints box) {
                final cols = box.maxWidth >= 900
                    ? 6
                    : (box.maxWidth >= 600 ? 4 : 2);
                const spacing = 8.0;
                final width = (box.maxWidth - (spacing * (cols - 1))) / cols;
                return Wrap(
                  spacing: spacing,
                  runSpacing: spacing,
                  children: visibleMacros.map((MacroSlotState m) {
                    final activeColor = m.recording
                        ? BroadcastColors.pgmRed
                        : (m.running
                              ? BroadcastColors.pvwGreen
                              : (m.used
                                    ? BroadcastColors.keyAmber
                                    : BroadcastColors.border));
                    return SizedBox(
                      width: width,
                      child: BroadcastPushButton(
                        label: m.used && m.name.isNotEmpty
                            ? 'M${m.index + 1}: ${m.name}'
                            : 'MACRO ${m.index + 1}',
                        subLabel: m.recording
                            ? 'RECORDING...'
                            : (m.running
                                  ? 'RUNNING...'
                                  : (m.used
                                        ? (m.description.isEmpty
                                              ? 'Tap to Run'
                                              : m.description)
                                        : 'Kosong • Tahan utk Rekam')),
                        height: 58,
                        active: m.recording || m.running || m.used,
                        activeColor: activeColor,
                        onTap: () {
                          if (m.used) {
                            ctrl.runMacro(m.index);
                          } else {
                            _openEditOrRecordSlotDialog(context, m);
                          }
                        },
                        onLongPress: () =>
                            _openEditOrRecordSlotDialog(context, m),
                      ),
                    );
                  }).toList(),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  void _openNewMacroRecordDialog(BuildContext context) {
    final firstEmpty = widget.controller.state.macros.firstWhere(
      (MacroSlotState m) => !m.used,
      orElse: () => widget.controller.state.macros.first,
    );
    _openEditOrRecordSlotDialog(context, firstEmpty, defaultRecord: true);
  }

  void _openEditOrRecordSlotDialog(
    BuildContext context,
    MacroSlotState slot, {
    bool defaultRecord = false,
  }) {
    final nameCtrl = TextEditingController(
      text: slot.name.isEmpty ? 'Macro ${slot.index + 1}' : slot.name,
    );
    final descCtrl = TextEditingController(text: slot.description);

    showDialog<void>(
      context: context,
      builder: (BuildContext ctx) {
        return AlertDialog(
          backgroundColor: BroadcastColors.bgPanel,
          title: Text('Macro Slot #${slot.index + 1}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Nama Macro'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: descCtrl,
                decoration: const InputDecoration(
                  labelText: 'Deskripsi / Catatan',
                ),
              ),
            ],
          ),
          actions: <Widget>[
            if (slot.used)
              TextButton(
                onPressed: () {
                  widget.controller.deleteMacro(slot.index);
                  Navigator.of(ctx).pop();
                },
                child: const Text(
                  'Hapus',
                  style: TextStyle(color: BroadcastColors.pgmRed),
                ),
              ),
            if (slot.used && !defaultRecord)
              OutlinedButton(
                onPressed: () {
                  widget.controller.updateMacroInfo(
                    slot.index,
                    nameCtrl.text.trim(),
                    descCtrl.text.trim(),
                  );
                  Navigator.of(ctx).pop();
                },
                child: const Text('Simpan Info'),
              ),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: BroadcastColors.pgmRed,
                foregroundColor: Colors.white,
              ),
              onPressed: () {
                widget.controller.startMacroRecord(
                  slot.index,
                  nameCtrl.text.trim(),
                  descCtrl.text.trim(),
                );
                Navigator.of(ctx).pop();
              },
              icon: const Icon(Icons.fiber_manual_record_rounded, size: 16),
              label: const Text('Mulai Rekam'),
            ),
          ],
        );
      },
    );
  }
}
