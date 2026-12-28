import 'package:material_ui/material_ui.dart';

import '../../controllers/gostream_controller.dart';
import '../../models/gostream_state.dart';
import '../../protocol/gostream_constants.dart';
import '../theme/broadcast_theme.dart';

class KeyersSuperSourceTab extends StatefulWidget {
  final GoStreamController controller;

  const KeyersSuperSourceTab({super.key, required this.controller});

  @override
  State<KeyersSuperSourceTab> createState() => _KeyersSuperSourceTabState();
}

class _KeyersSuperSourceTabState extends State<KeyersSuperSourceTab> {
  int _subSection =
      0; // 0: USK, 1: DSK, 2: SuperSource, 3: Media & Playback, 4: Color Back
  int _selectedUskIndex = 0;
  int _selectedDskIndex = 0;
  int _selectedMpIndex = 0;

  @override
  Widget build(BuildContext context) {
    final s = widget.controller.state;
    return Column(
      children: <Widget>[
        // Palette selector bar matching OSEE GoStream Desktop Right Inspector
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: const BoxDecoration(
            color: BroadcastColors.bgPanel,
            border: Border(bottom: BorderSide(color: BroadcastColors.border)),
          ),
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: <Widget>[
                _paletteChip(
                  0,
                  'Upstream Key (USK)',
                  Icons.picture_in_picture_alt_rounded,
                ),
                const SizedBox(width: 8),
                _paletteChip(
                  1,
                  'Downstream Key (DSK)',
                  Icons.subtitles_rounded,
                ),
                const SizedBox(width: 8),
                _paletteChip(2, 'SuperSource', Icons.grid_view_rounded),
                const SizedBox(width: 8),
                _paletteChip(3, 'Media & Playback', Icons.perm_media_rounded),
                const SizedBox(width: 8),
                _paletteChip(4, 'Color Generators', Icons.palette_rounded),
              ],
            ),
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(12),
            child: switch (_subSection) {
              0 => _buildUskEditor(s),
              1 => _buildDskEditor(s),
              2 => _buildSuperSourceEditor(s),
              3 => _buildMediaAndPlaybackEditor(s),
              _ => _buildColorGeneratorsEditor(s),
            },
          ),
        ),
      ],
    );
  }

  Widget _paletteChip(int index, String label, IconData icon) {
    final selected = _subSection == index;
    return ChoiceChip(
      avatar: Icon(
        icon,
        size: 16,
        color: selected
            ? BroadcastColors.accentCyan
            : BroadcastColors.textMuted,
      ),
      label: Text(
        label,
        style: TextStyle(
          fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
          fontSize: 12,
        ),
      ),
      selected: selected,
      selectedColor: BroadcastColors.accentCyan.withValues(alpha: 0.2),
      onSelected: (_) => setState(() => _subSection = index),
    );
  }

  // ---------------------------------------------------------------------------
  // 1. UPSTREAM KEYER (PIP / CHROMA / LUMA / PATTERN)
  // ---------------------------------------------------------------------------
  Widget _buildUskEditor(GoStreamState s) {
    final safeIdx = _selectedUskIndex.clamp(0, s.keyCount - 1);
    final usk = s.uskSlots[safeIdx];
    final ctrl = widget.controller;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: BroadcastColors.bgPanel,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: BroadcastColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Expanded(
                child: SectionHeader(
                  title: 'Upstream Keyer (Luma / Chroma / Pattern / PIP)',
                  icon: Icons.picture_in_picture_alt_rounded,
                ),
              ),
              if (s.keyCount > 1)
                SegmentedButton<int>(
                  segments: List<ButtonSegment<int>>.generate(
                    s.keyCount,
                    (int i) => ButtonSegment<int>(
                      value: i,
                      label: Text('USK ${i + 1}'),
                    ),
                  ),
                  selected: <int>{safeIdx},
                  onSelectionChanged: (Set<int> v) =>
                      setState(() => _selectedUskIndex = v.first),
                ),
            ],
          ),
          const SizedBox(height: 12),

          // USK On-Air, PVW Enable, and Key Type selector
          Wrap(
            spacing: 10,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              SizedBox(
                width: 130,
                child: BroadcastPushButton(
                  label: usk.onAir ? 'USK ON AIR' : 'USK OFF AIR',
                  height: 46,
                  active: usk.onAir,
                  activeColor: BroadcastColors.pgmRed,
                  onTap: () => ctrl.setUskOnAir(safeIdx, !usk.onAir),
                ),
              ),
              SizedBox(
                width: 130,
                child: BroadcastPushButton(
                  label: 'PVW ENABLE',
                  height: 46,
                  active: usk.enabled,
                  activeColor: BroadcastColors.pvwGreen,
                  onTap: () => ctrl.setUskPreviewEnable(safeIdx, !usk.enabled),
                ),
              ),
              SegmentedButton<int>(
                segments: const <ButtonSegment<int>>[
                  ButtonSegment<int>(value: 3, label: Text('PIP')),
                  ButtonSegment<int>(value: 1, label: Text('Chroma')),
                  ButtonSegment<int>(value: 0, label: Text('Luma')),
                  ButtonSegment<int>(value: 2, label: Text('Pattern')),
                ],
                selected: <int>{usk.keyType},
                onSelectionChanged: (Set<int> v) =>
                    ctrl.setUskType(safeIdx, v.first),
              ),
            ],
          ),
          const Divider(height: 22),

          if (usk.keyType == 3) _buildPipControls(safeIdx, usk, s),
          if (usk.keyType == 1) _buildChromaControls(safeIdx, usk, s),
          if (usk.keyType == 0) _buildLumaControls(safeIdx, usk, s),
          if (usk.keyType == 2) _buildPatternControls(safeIdx, usk, s),
        ],
      ),
    );
  }

  Widget _buildPipControls(int keyIdx, UskSlotState usk, GoStreamState s) {
    final ctrl = widget.controller;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        // Interactive Touch Drag-and-Drop 16:9 PIP Canvas!
        const Text(
          'Sentuh / Geser kotak PIP langsung di layar 16:9 atau pilih preset sudut:',
          style: TextStyle(fontSize: 12, color: BroadcastColors.textMuted),
        ),
        const SizedBox(height: 8),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: LayoutBuilder(
                builder: (BuildContext context, BoxConstraints box) {
                  return GestureDetector(
                    onPanUpdate: (DragUpdateDetails d) {
                      final dxNorm =
                          (d.localPosition.dx / box.maxWidth) * 2 - 1;
                      final dyNorm =
                          1 - (d.localPosition.dy / box.maxHeight) * 2;
                      ctrl.updateUskPip(
                        keyIdx,
                        x: (dxNorm * 16.0).clamp(-16.0, 16.0),
                        y: (dyNorm * 9.0).clamp(-9.0, 9.0),
                      );
                    },
                    onTapDown: (TapDownDetails d) {
                      final dxNorm =
                          (d.localPosition.dx / box.maxWidth) * 2 - 1;
                      final dyNorm =
                          1 - (d.localPosition.dy / box.maxHeight) * 2;
                      ctrl.updateUskPip(
                        keyIdx,
                        x: (dxNorm * 16.0).clamp(-16.0, 16.0),
                        y: (dyNorm * 9.0).clamp(-9.0, 9.0),
                      );
                    },
                    child: Container(
                      decoration: BoxDecoration(
                        color: BroadcastColors.bgDeep,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: BroadcastColors.border),
                      ),
                      child: Stack(
                        children: <Widget>[
                          Center(
                            child: Text(
                              'BG: ${GoStreamSourceId.shortLabel(s.pgmSrc, s.customSourceNames)}',
                              style: const TextStyle(
                                color: Colors.white24,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          Align(
                            alignment: Alignment(
                              (usk.pipX / 16.0).clamp(-1.0, 1.0),
                              (-usk.pipY / 9.0).clamp(-1.0, 1.0),
                            ),
                            child: FractionallySizedBox(
                              widthFactor: (usk.pipSize / 100.0).clamp(
                                0.15,
                                0.95,
                              ),
                              heightFactor: (usk.pipSize / 100.0).clamp(
                                0.15,
                                0.95,
                              ),
                              child: Container(
                                decoration: BoxDecoration(
                                  color: BroadcastColors.accentCyan.withValues(
                                    alpha: 0.25,
                                  ),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: usk.pipBorderEnabled
                                        ? HSVColor.fromAHSV(
                                            1.0,
                                            usk.pipBorderHue.clamp(0, 359),
                                            (usk.pipBorderSaturation / 100)
                                                .clamp(0, 1),
                                            (usk.pipBorderBrightness / 100)
                                                .clamp(0, 1),
                                          ).toColor()
                                        : BroadcastColors.accentCyan,
                                    width: usk.pipBorderEnabled
                                        ? (usk.pipBorderWidth / 2).clamp(1.5, 6)
                                        : 1.5,
                                  ),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  'PIP: ${GoStreamSourceId.shortLabel(usk.pipFillSource, s.customSourceNames)}\n(${usk.pipX.toStringAsFixed(1)}, ${usk.pipY.toStringAsFixed(1)})',
                                  textAlign: TextAlign.center,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),

        // Quick PIP Corner Presets
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            ActionChip(
              label: const Text('Top-Left'),
              onPressed: () =>
                  ctrl.updateUskPip(keyIdx, x: -9.6, y: 4.8, size: 33),
            ),
            ActionChip(
              label: const Text('Top-Right'),
              onPressed: () =>
                  ctrl.updateUskPip(keyIdx, x: 9.6, y: 4.8, size: 33),
            ),
            ActionChip(
              label: const Text('Bottom-Left'),
              onPressed: () =>
                  ctrl.updateUskPip(keyIdx, x: -9.6, y: -4.8, size: 33),
            ),
            ActionChip(
              label: const Text('Bottom-Right'),
              onPressed: () =>
                  ctrl.updateUskPip(keyIdx, x: 9.6, y: -4.8, size: 33),
            ),
            ActionChip(
              label: const Text('Center 50%'),
              onPressed: () =>
                  ctrl.updateUskPip(keyIdx, x: 0.0, y: 0.0, size: 50),
            ),
          ],
        ),
        const SizedBox(height: 12),

        _sourceDropdownRow(
          label: 'PIP Fill Source',
          value: usk.pipFillSource,
          sources: s.inputSources,
          onChanged: (int v) => ctrl.updateUskPip(keyIdx, fillSource: v),
        ),
        LabeledSliderRow(
          label: 'PIP Size',
          value: usk.pipSize,
          min: 10,
          max: 100,
          valueText: '${usk.pipSize.round()}%',
          onChanged: (double v) => ctrl.updateUskPip(keyIdx, size: v),
        ),
        LabeledSliderRow(
          label: 'X Position',
          value: usk.pipX,
          min: -16.0,
          max: 16.0,
          valueText: usk.pipX.toStringAsFixed(1),
          onChanged: (double v) => ctrl.updateUskPip(keyIdx, x: v),
        ),
        LabeledSliderRow(
          label: 'Y Position',
          value: usk.pipY,
          min: -9.0,
          max: 9.0,
          valueText: usk.pipY.toStringAsFixed(1),
          onChanged: (double v) => ctrl.updateUskPip(keyIdx, y: v),
        ),
        const Divider(height: 18),
        BroadcastSwitchTile(
          title: const Text('PIP Border Enable'),
          value: usk.pipBorderEnabled,
          onChanged: (bool v) => ctrl.updateUskPip(keyIdx, borderEnabled: v),
        ),
        if (usk.pipBorderEnabled) ...<Widget>[
          LabeledSliderRow(
            label: 'Border Width',
            value: usk.pipBorderWidth,
            min: 0,
            max: 15,
            valueText: '${usk.pipBorderWidth.round()} px',
            onChanged: (double v) => ctrl.updateUskPip(keyIdx, borderWidth: v),
          ),
          LabeledSliderRow(
            label: 'Border Hue',
            value: usk.pipBorderHue,
            min: 0,
            max: 359,
            valueText: '${usk.pipBorderHue.round()}°',
            onChanged: (double v) => ctrl.updateUskPip(keyIdx, borderHue: v),
          ),
          LabeledSliderRow(
            label: 'Border Sat',
            value: usk.pipBorderSaturation,
            min: 0,
            max: 100,
            valueText: '${usk.pipBorderSaturation.round()}%',
            onChanged: (double v) => ctrl.updateUskPip(keyIdx, borderSat: v),
          ),
        ],
        BroadcastSwitchTile(
          title: const Text('PIP Crop / Mask Enable'),
          value: usk.pipMask.enabled,
          onChanged: (bool v) => ctrl.updateUskPip(keyIdx, maskEnabled: v),
        ),
        if (usk.pipMask.enabled) ...<Widget>[
          LabeledSliderRow(
            label: 'Mask Left',
            value: usk.pipMask.left,
            min: 0,
            max: 100,
            valueText: '${usk.pipMask.left.round()}%',
            onChanged: (double v) => ctrl.updateUskPip(keyIdx, maskL: v),
          ),
          LabeledSliderRow(
            label: 'Mask Right',
            value: usk.pipMask.right,
            min: 0,
            max: 100,
            valueText: '${usk.pipMask.right.round()}%',
            onChanged: (double v) => ctrl.updateUskPip(keyIdx, maskR: v),
          ),
          LabeledSliderRow(
            label: 'Mask Top',
            value: usk.pipMask.top,
            min: 0,
            max: 100,
            valueText: '${usk.pipMask.top.round()}%',
            onChanged: (double v) => ctrl.updateUskPip(keyIdx, maskT: v),
          ),
          LabeledSliderRow(
            label: 'Mask Bottom',
            value: usk.pipMask.bottom,
            min: 0,
            max: 100,
            valueText: '${usk.pipMask.bottom.round()}%',
            onChanged: (double v) => ctrl.updateUskPip(keyIdx, maskB: v),
          ),
        ],
      ],
    );
  }

  Widget _buildChromaControls(int keyIdx, UskSlotState usk, GoStreamState s) {
    final ctrl = widget.controller;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        _sourceDropdownRow(
          label: 'Chroma Fill',
          value: usk.chromaFillSource,
          sources: s.inputSources,
          onChanged: (int v) => ctrl.updateUskChroma(keyIdx, fillSource: v),
        ),
        const SizedBox(height: 8),
        BroadcastSwitchTile(
          title: const Text('Chroma Color Sample Cursor (Green/Blue Screen)'),
          value: usk.chromaSampleActive,
          onChanged: (bool v) => ctrl.updateUskChroma(keyIdx, sampleEnable: v),
        ),
        LabeledSliderRow(
          label: 'Sample X',
          value: usk.chromaSmpX,
          min: -16.0,
          max: 16.0,
          valueText: usk.chromaSmpX.toStringAsFixed(1),
          onChanged: (double v) => ctrl.updateUskChroma(keyIdx, smpX: v),
        ),
        LabeledSliderRow(
          label: 'Sample Y',
          value: usk.chromaSmpY,
          min: -9.0,
          max: 9.0,
          valueText: usk.chromaSmpY.toStringAsFixed(1),
          onChanged: (double v) => ctrl.updateUskChroma(keyIdx, smpY: v),
        ),
        LabeledSliderRow(
          label: 'Foreground',
          value: usk.chromaForeground,
          min: 0,
          max: 100,
          valueText: '${usk.chromaForeground.round()}%',
          onChanged: (double v) => ctrl.updateUskChroma(keyIdx, foreground: v),
        ),
        LabeledSliderRow(
          label: 'Background',
          value: usk.chromaBackground,
          min: 0,
          max: 100,
          valueText: '${usk.chromaBackground.round()}%',
          onChanged: (double v) => ctrl.updateUskChroma(keyIdx, background: v),
        ),
        LabeledSliderRow(
          label: 'Key Edge',
          value: usk.chromaKeyEdge,
          min: 0,
          max: 100,
          valueText: '${usk.chromaKeyEdge.round()}%',
          onChanged: (double v) => ctrl.updateUskChroma(keyIdx, keyEdge: v),
        ),
        BroadcastSwitchTile(
          title: const Text('Flying Key Resize / Position'),
          value: usk.chromaResize,
          onChanged: (bool v) => ctrl.updateUskChroma(keyIdx, resize: v),
        ),
        if (usk.chromaResize) ...<Widget>[
          LabeledSliderRow(
            label: 'Size',
            value: usk.chromaSize,
            min: 10,
            max: 100,
            valueText: '${usk.chromaSize.round()}%',
            onChanged: (double v) => ctrl.updateUskChroma(keyIdx, size: v),
          ),
          LabeledSliderRow(
            label: 'X Pos',
            value: usk.chromaX,
            min: -16,
            max: 16,
            valueText: usk.chromaX.toStringAsFixed(1),
            onChanged: (double v) => ctrl.updateUskChroma(keyIdx, x: v),
          ),
          LabeledSliderRow(
            label: 'Y Pos',
            value: usk.chromaY,
            min: -9,
            max: 9,
            valueText: usk.chromaY.toStringAsFixed(1),
            onChanged: (double v) => ctrl.updateUskChroma(keyIdx, y: v),
          ),
        ],
      ],
    );
  }

  Widget _buildLumaControls(int keyIdx, UskSlotState usk, GoStreamState s) {
    final ctrl = widget.controller;
    final keyCapableSources = <int>{
      ...s.inputSources,
      GoStreamSourceId.mp1Key,
      GoStreamSourceId.mp2Key,
    }.toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        _sourceDropdownRow(
          label: 'Luma Fill',
          value: usk.lumaFillSource,
          sources: keyCapableSources,
          onChanged: (int v) => ctrl.updateUskLuma(keyIdx, fillSource: v),
        ),
        const SizedBox(height: 8),
        _sourceDropdownRow(
          label: 'Luma Key',
          value: usk.lumaKeySource,
          sources: keyCapableSources,
          onChanged: (int v) => ctrl.updateUskLuma(keyIdx, keySource: v),
        ),
        BroadcastSwitchTile(
          title: const Text('Pre-Multiplied Alpha Key'),
          value: usk.lumaPreMultiplied,
          onChanged: (bool v) => ctrl.updateUskLuma(keyIdx, preMultiplied: v),
        ),
        if (!usk.lumaPreMultiplied) ...<Widget>[
          LabeledSliderRow(
            label: 'Clip',
            value: usk.lumaClip,
            min: 0,
            max: 100,
            valueText: '${usk.lumaClip.round()}%',
            onChanged: (double v) => ctrl.updateUskLuma(keyIdx, clip: v),
          ),
          LabeledSliderRow(
            label: 'Gain',
            value: usk.lumaGain,
            min: 0,
            max: 100,
            valueText: '${usk.lumaGain.round()}%',
            onChanged: (double v) => ctrl.updateUskLuma(keyIdx, gain: v),
          ),
          BroadcastSwitchTile(
            title: const Text('Invert Key Signal'),
            value: usk.lumaInvert,
            onChanged: (bool v) => ctrl.updateUskLuma(keyIdx, invert: v),
          ),
        ],
        BroadcastSwitchTile(
          title: const Text('Resize & Position Luma Key'),
          value: usk.lumaResize,
          onChanged: (bool v) => ctrl.updateUskLuma(keyIdx, resize: v),
        ),
        if (usk.lumaResize) ...<Widget>[
          LabeledSliderRow(
            label: 'Size',
            value: usk.lumaSize,
            min: 10,
            max: 100,
            valueText: '${usk.lumaSize.round()}%',
            onChanged: (double v) => ctrl.updateUskLuma(keyIdx, size: v),
          ),
          LabeledSliderRow(
            label: 'X Pos',
            value: usk.lumaX,
            min: -16,
            max: 16,
            valueText: usk.lumaX.toStringAsFixed(1),
            onChanged: (double v) => ctrl.updateUskLuma(keyIdx, x: v),
          ),
          LabeledSliderRow(
            label: 'Y Pos',
            value: usk.lumaY,
            min: -9,
            max: 9,
            valueText: usk.lumaY.toStringAsFixed(1),
            onChanged: (double v) => ctrl.updateUskLuma(keyIdx, y: v),
          ),
        ],
      ],
    );
  }

  Widget _buildPatternControls(int keyIdx, UskSlotState usk, GoStreamState s) {
    final ctrl = widget.controller;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        _sourceDropdownRow(
          label: 'Pattern Fill',
          value: usk.patternFillSource,
          sources: s.inputSources,
          onChanged: (int v) => ctrl.updateUskPattern(keyIdx, fillSource: v),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: List<Widget>.generate(kWipePatternNames.length, (int i) {
            return ChoiceChip(
              label: Text(
                kWipePatternNames[i],
                style: const TextStyle(fontSize: 11),
              ),
              selected: usk.patternWipeIndex == i,
              onSelected: (_) => ctrl.updateUskPattern(keyIdx, wipePattern: i),
            );
          }),
        ),
        const SizedBox(height: 10),
        LabeledSliderRow(
          label: 'Pattern Size',
          value: usk.patternWipeSize,
          min: 0,
          max: 100,
          valueText: '${usk.patternWipeSize.round()}%',
          onChanged: (double v) => ctrl.updateUskPattern(keyIdx, wipeSize: v),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 2. DOWNSTREAM KEYER (DSK)
  // ---------------------------------------------------------------------------
  Widget _buildDskEditor(GoStreamState s) {
    final safeIdx = _selectedDskIndex.clamp(0, s.dskCount - 1);
    final dsk = s.dskSlots[safeIdx];
    final ctrl = widget.controller;
    final dskSources = <int>{
      ...s.inputSources,
      GoStreamSourceId.mp1Key,
      GoStreamSourceId.mp2Key,
    }.toList();

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: BroadcastColors.bgPanel,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: BroadcastColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              const Expanded(
                child: SectionHeader(
                  title: 'Downstream Keyer (Lower Thirds / Bug Logo Overlay)',
                  icon: Icons.subtitles_rounded,
                  accent: BroadcastColors.keyAmber,
                ),
              ),
              if (s.dskCount > 1)
                SegmentedButton<int>(
                  segments: List<ButtonSegment<int>>.generate(
                    s.dskCount,
                    (int i) => ButtonSegment<int>(
                      value: i,
                      label: Text('DSK ${i + 1}'),
                    ),
                  ),
                  selected: <int>{safeIdx},
                  onSelectionChanged: (Set<int> v) =>
                      setState(() => _selectedDskIndex = v.first),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: BroadcastPushButton(
                  label: dsk.onAir ? 'DSK ON AIR' : 'DSK OFF AIR',
                  height: 48,
                  active: dsk.onAir,
                  activeColor: BroadcastColors.pgmRed,
                  onTap: () => ctrl.updateDsk(safeIdx, onAir: !dsk.onAir),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: BroadcastPushButton(
                  label: 'DSK PVW / TIE',
                  height: 48,
                  active: dsk.enabled,
                  activeColor: BroadcastColors.pvwGreen,
                  onTap: () => ctrl.updateDsk(safeIdx, pvwEnable: !dsk.enabled),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          _sourceDropdownRow(
            label: 'Fill Source',
            value: dsk.fillSource,
            sources: dskSources,
            onChanged: (int v) => ctrl.updateDsk(safeIdx, fillSource: v),
          ),
          const SizedBox(height: 8),
          _sourceDropdownRow(
            label: 'Key Source',
            value: dsk.keySource,
            sources: dskSources,
            onChanged: (int v) => ctrl.updateDsk(safeIdx, keySource: v),
          ),
          const SizedBox(height: 8),
          BroadcastSwitchTile(
            title: const Text('Pre-Multiplied Alpha (PNG Transparan MP1/MP2)'),
            value: dsk.preMultipliedKey,
            onChanged: (bool v) => ctrl.updateDsk(safeIdx, preMultiplied: v),
          ),
          LabeledSliderRow(
            label: 'Clip',
            value: dsk.clip,
            min: 0,
            max: 100,
            valueText: '${dsk.clip.round()}%',
            onChanged: (double v) => ctrl.updateDsk(safeIdx, clip: v),
          ),
          LabeledSliderRow(
            label: 'Gain',
            value: dsk.gain,
            min: 0,
            max: 100,
            valueText: '${dsk.gain.round()}%',
            onChanged: (double v) => ctrl.updateDsk(safeIdx, gain: v),
          ),
          BroadcastSwitchTile(
            title: const Text('Invert Key'),
            value: dsk.invert,
            onChanged: (bool v) => ctrl.updateDsk(safeIdx, invert: v),
          ),
          BroadcastSwitchTile(
            title: const Text('Enable DSK Mask'),
            value: dsk.mask.enabled,
            onChanged: (bool v) => ctrl.updateDsk(safeIdx, maskEnabled: v),
          ),
          if (dsk.mask.enabled) ...<Widget>[
            LabeledSliderRow(
              label: 'Mask Left',
              value: dsk.mask.left,
              min: 0,
              max: 100,
              valueText: '${dsk.mask.left.round()}%',
              onChanged: (double v) => ctrl.updateDsk(safeIdx, maskL: v),
            ),
            LabeledSliderRow(
              label: 'Mask Right',
              value: dsk.mask.right,
              min: 0,
              max: 100,
              valueText: '${dsk.mask.right.round()}%',
              onChanged: (double v) => ctrl.updateDsk(safeIdx, maskR: v),
            ),
            LabeledSliderRow(
              label: 'Mask Top',
              value: dsk.mask.top,
              min: 0,
              max: 100,
              valueText: '${dsk.mask.top.round()}%',
              onChanged: (double v) => ctrl.updateDsk(safeIdx, maskT: v),
            ),
            LabeledSliderRow(
              label: 'Mask Bottom',
              value: dsk.mask.bottom,
              min: 0,
              max: 100,
              valueText: '${dsk.mask.bottom.round()}%',
              onChanged: (double v) => ctrl.updateDsk(safeIdx, maskB: v),
            ),
          ],
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 3. SUPERSOURCE / MULTISOURCE
  // ---------------------------------------------------------------------------
  Widget _buildSuperSourceEditor(GoStreamState s) {
    final ctrl = widget.controller;
    final winCount = s.multiSourceWindowCount;

    return Container(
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
            title: 'SuperSource / MultiSource Layout Studio',
            icon: Icons.grid_view_rounded,
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 8,
            children: <Widget>[
              SizedBox(
                width: 150,
                child: BroadcastPushButton(
                  label: s.multiSourceEnabled
                      ? 'S/SRC ENABLED'
                      : 'ENABLE S/SRC',
                  height: 46,
                  active: s.multiSourceEnabled,
                  activeColor: BroadcastColors.accentCyan,
                  onTap: () =>
                      ctrl.updateMultiSource(enabled: !s.multiSourceEnabled),
                ),
              ),
              SizedBox(
                width: 145,
                child: BroadcastPushButton(
                  label: 'SEND TO PVW',
                  height: 46,
                  active: s.pvwSrc == GoStreamSourceId.multiSource,
                  activeColor: BroadcastColors.pvwGreen,
                  onTap: () => ctrl.selectPvw(GoStreamSourceId.multiSource),
                ),
              ),
              SizedBox(
                width: 145,
                child: BroadcastPushButton(
                  label: 'CUT TO PGM',
                  height: 46,
                  active: s.pgmSrc == GoStreamSourceId.multiSource,
                  activeColor: BroadcastColors.pgmRed,
                  onTap: () => ctrl.selectPgm(GoStreamSourceId.multiSource),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Text(
            'Layout Style (OSEE GoStream Desktop):',
            style: TextStyle(fontSize: 12, color: BroadcastColors.textMuted),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: List<Widget>.generate(kMultiSourceLayoutNames.length, (
              int i,
            ) {
              return ChoiceChip(
                label: Text(
                  kMultiSourceLayoutNames[i],
                  style: const TextStyle(fontSize: 11.5),
                ),
                selected: s.multiSourceStyle == i,
                onSelected: (_) => ctrl.updateMultiSource(style: i),
              );
            }),
          ),
          const SizedBox(height: 12),
          _sourceDropdownRow(
            label: 'Background Fill',
            value: s.multiSourceFillSource,
            sources: s.inputSources,
            onChanged: (int v) => ctrl.updateMultiSource(fillSource: v),
          ),
          LabeledSliderRow(
            label: 'Vertical Offset',
            value: s.multiSourceControlY,
            min: -4.5,
            max: 4.5,
            valueText: s.multiSourceControlY.toStringAsFixed(1),
            onChanged: (double v) => ctrl.updateMultiSource(controlY: v),
          ),
          const Divider(height: 22),

          // Per-window configuration cards
          ...List<Widget>.generate(winCount, (int idx) {
            final w = s.multiSourceWindows[idx];
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: BroadcastColors.bgCard,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: BroadcastColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Text(
                        'Window ${idx + 1}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: BroadcastColors.accentCyan,
                        ),
                      ),
                      const Spacer(),
                      if (s.deviceModel == GoStreamModelType.duet8Iso)
                        Switch.adaptive(
                          value: w.enabled,
                          onChanged: (bool v) =>
                              ctrl.updateMultiSourceWindow(idx, enabled: v),
                        ),
                    ],
                  ),
                  _sourceDropdownRow(
                    label: 'Video Source',
                    value: w.sourceId,
                    sources: s.inputSources,
                    onChanged: (int v) =>
                        ctrl.updateMultiSourceWindow(idx, sourceId: v),
                  ),
                  LabeledSliderRow(
                    label: 'Border Width',
                    value: w.borderWidth,
                    min: 0,
                    max: 10,
                    valueText: '${w.borderWidth.round()} px',
                    onChanged: (double v) =>
                        ctrl.updateMultiSourceWindow(idx, borderWidth: v),
                  ),
                  LabeledSliderRow(
                    label: 'Border Hue',
                    value: w.borderHue,
                    min: 0,
                    max: 359,
                    valueText: '${w.borderHue.round()}°',
                    onChanged: (double v) =>
                        ctrl.updateMultiSourceWindow(idx, borderHue: v),
                  ),
                  LabeledSliderRow(
                    label: 'Crop Left',
                    value: w.cropLeft,
                    min: 0,
                    max: 100,
                    valueText: '${w.cropLeft.round()}%',
                    onChanged: (double v) =>
                        ctrl.updateMultiSourceWindow(idx, cropL: v),
                  ),
                  LabeledSliderRow(
                    label: 'Crop Right',
                    value: w.cropRight,
                    min: 0,
                    max: 100,
                    valueText: '${w.cropRight.round()}%',
                    onChanged: (double v) =>
                        ctrl.updateMultiSourceWindow(idx, cropR: v),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // 4. MEDIA PLAYERS (32 STILLS) & SD/SSD VIDEO PLAYBACK
  // ---------------------------------------------------------------------------
  Widget _buildMediaAndPlaybackEditor(GoStreamState s) {
    final ctrl = widget.controller;
    final mp = s.mediaPlayers[_selectedMpIndex];
    final player = s.playbackSlots.first;

    return Column(
      children: <Widget>[
        // Media Player Still Bank (MP1 / MP2)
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
              Row(
                children: <Widget>[
                  const Expanded(
                    child: SectionHeader(
                      title: 'Media Players (MP 1 & MP 2 • 32 Still Pool)',
                      icon: Icons.image_rounded,
                    ),
                  ),
                  SegmentedButton<int>(
                    segments: const <ButtonSegment<int>>[
                      ButtonSegment<int>(value: 0, label: Text('MP 1')),
                      ButtonSegment<int>(value: 1, label: Text('MP 2')),
                    ],
                    selected: <int>{_selectedMpIndex},
                    onSelectionChanged: (Set<int> v) =>
                        setState(() => _selectedMpIndex = v.first),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'Slot Aktif MP ${_selectedMpIndex + 1}: Still #${mp.stillIndex + 1} (${s.stillPaths[mp.stillIndex].isEmpty ? "Empty Slot" : s.stillPaths[mp.stillIndex]})',
                style: const TextStyle(
                  fontSize: 12,
                  color: BroadcastColors.accentCyan,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: List<Widget>.generate(32, (int slot) {
                  final active = mp.stillIndex == slot;
                  final fileName = s.stillPaths[slot];
                  return SizedBox(
                    width: 102,
                    child: BroadcastPushButton(
                      label: 'STILL ${slot + 1}',
                      subLabel: fileName.isEmpty
                          ? 'Slot ${slot + 1}'
                          : fileName,
                      height: 48,
                      compact: true,
                      active: active,
                      activeColor: BroadcastColors.accentCyan,
                      onTap: () =>
                          ctrl.selectMediaPlayerStill(_selectedMpIndex, slot),
                    ),
                  );
                }),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        // SD Card / USB SSD Video Playback Transport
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
                title: 'SD / SSD Video Playback (AUX Video Player)',
                icon: Icons.movie_creation_rounded,
                accent: BroadcastColors.pvwGreen,
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                initialValue: s.playbackFiles.contains(player.selectedFile)
                    ? player.selectedFile
                    : s.playbackFiles.first,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Pilih File Video SD Card',
                  isDense: true,
                ),
                items: s.playbackFiles
                    .map(
                      (String f) =>
                          DropdownMenuItem<String>(value: f, child: Text(f)),
                    )
                    .toList(),
                onChanged: (String? f) {
                  if (f != null) ctrl.updatePlayback(0, fileName: f);
                },
              ),
              const SizedBox(height: 12),
              LinearProgressIndicator(
                value: player.playheadProgress,
                minHeight: 7,
                borderRadius: BorderRadius.circular(4),
                backgroundColor: BroadcastColors.bgDeep,
                color: BroadcastColors.pvwGreen,
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: <Widget>[
                  SizedBox(
                    width: 110,
                    child: BroadcastPushButton(
                      label: 'PLAY',
                      icon: Icons.play_arrow_rounded,
                      height: 52,
                      active: player.playStatus == 1,
                      activeColor: BroadcastColors.pvwGreen,
                      onTap: () => ctrl.updatePlayback(0, playStatus: 1),
                    ),
                  ),
                  SizedBox(
                    width: 110,
                    child: BroadcastPushButton(
                      label: 'PAUSE',
                      icon: Icons.pause_rounded,
                      height: 52,
                      active: player.playStatus == 2,
                      activeColor: BroadcastColors.keyAmber,
                      onTap: () => ctrl.updatePlayback(0, playStatus: 2),
                    ),
                  ),
                  SizedBox(
                    width: 110,
                    child: BroadcastPushButton(
                      label: 'STOP',
                      icon: Icons.stop_rounded,
                      height: 52,
                      active: player.playStatus == 0,
                      activeColor: BroadcastColors.pgmRed,
                      onTap: () => ctrl.updatePlayback(0, playStatus: 0),
                    ),
                  ),
                  FilterChip(
                    label: const Text('Repeat / Loop'),
                    selected: player.repeat,
                    onSelected: (bool v) => ctrl.updatePlayback(0, repeat: v),
                  ),
                  FilterChip(
                    label: const Text('OSD Progress Bar'),
                    selected: player.showProgressBar,
                    onSelected: (bool v) =>
                        ctrl.updatePlayback(0, progressBar: v),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                initialValue: s.playbackModes.contains(player.mode)
                    ? player.mode
                    : s.playbackModes.first,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Playback Group Mode',
                  isDense: true,
                ),
                items: s.playbackModes
                    .map(
                      (String m) =>
                          DropdownMenuItem<String>(value: m, child: Text(m)),
                    )
                    .toList(),
                onChanged: (String? m) {
                  if (m != null) ctrl.updatePlayback(0, mode: m);
                },
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ---------------------------------------------------------------------------
  // 5. COLOR GENERATORS (COLOR 1 & COLOR 2)
  // ---------------------------------------------------------------------------
  Widget _buildColorGeneratorsEditor(GoStreamState s) {
    final ctrl = widget.controller;
    return Column(
      children: List<Widget>.generate(2, (int idx) {
        final col = s.colorGenerators[idx];
        final previewColor = HSVColor.fromAHSV(
          1.0,
          col.hue.clamp(0, 359),
          (col.saturation / 100.0).clamp(0.0, 1.0),
          (col.brightness / 100.0).clamp(0.0, 1.0),
        ).toColor();

        return Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: BroadcastColors.bgPanel,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: BroadcastColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                children: <Widget>[
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: previewColor,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.white54),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Text(
                    'COLOR GENERATOR ${idx + 1}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.8,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              LabeledSliderRow(
                label: 'Hue (0-359°)',
                value: col.hue,
                min: 0,
                max: 359,
                valueText: '${col.hue.round()}°',
                onChanged: (double v) => ctrl.updateColorGenerator(idx, hue: v),
              ),
              LabeledSliderRow(
                label: 'Saturation',
                value: col.saturation,
                min: 0,
                max: 100,
                valueText: '${col.saturation.round()}%',
                onChanged: (double v) =>
                    ctrl.updateColorGenerator(idx, saturation: v),
              ),
              LabeledSliderRow(
                label: 'Brightness',
                value: col.brightness,
                min: 0,
                max: 100,
                valueText: '${col.brightness.round()}%',
                onChanged: (double v) =>
                    ctrl.updateColorGenerator(idx, brightness: v),
              ),
            ],
          ),
        );
      }),
    );
  }

  Widget _sourceDropdownRow({
    required String label,
    required int value,
    required List<int> sources,
    required ValueChanged<int> onChanged,
  }) {
    final safeVal = sources.contains(value) ? value : sources.first;
    return Row(
      children: <Widget>[
        SizedBox(
          width: 105,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              color: BroadcastColors.textMuted,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Expanded(
          child: DropdownButtonFormField<int>(
            initialValue: safeVal,
            isExpanded: true,
            isDense: true,
            items: sources
                .map(
                  (int id) => DropdownMenuItem<int>(
                    value: id,
                    child: Text(GoStreamSourceId.fullLabel(id)),
                  ),
                )
                .toList(),
            onChanged: (int? v) {
              if (v != null) onChanged(v);
            },
          ),
        ),
      ],
    );
  }
}
