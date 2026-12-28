import 'package:material_ui/material_ui.dart';

import '../../controllers/gostream_controller.dart';
import '../../models/gostream_state.dart';
import '../../protocol/gostream_constants.dart';
import '../theme/broadcast_theme.dart';

class SwitcherTab extends StatelessWidget {
  final GoStreamController controller;

  const SwitcherTab({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final s = controller.state;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final isWide = constraints.maxWidth >= 900;
        return SingleChildScrollView(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              // 1. Live PVW / PGM Dual Multiview Monitor Simulation Bar
              _buildDualMonitorPreview(context, s),
              const SizedBox(height: 12),

              // 2. Main Switcher Console (PGM/PVW Buses + Transition / T-Bar)
              if (isWide)
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Expanded(flex: 7, child: _buildProgramPreviewBuses(s)),
                    const SizedBox(width: 12),
                    Expanded(flex: 4, child: _buildTransitionBlock(s)),
                  ],
                )
              else ...<Widget>[
                _buildProgramPreviewBuses(s),
                const SizedBox(height: 12),
                _buildTransitionBlock(s),
              ],

              const SizedBox(height: 12),
              // 3. Transition Style Inspector (Mix / Dip / Wipe / FTB parameters)
              _buildTransitionParametersCard(s),
            ],
          ),
        );
      },
    );
  }

  Widget _buildDualMonitorPreview(BuildContext context, GoStreamState s) {
    final pvwFirst = s.multiviewLayout == 1;
    final pvwBox = _MonitorViewport(
      title: 'PREVIEW (PVW)',
      sourceLabel: GoStreamSourceId.shortLabel(s.pvwSrc, s.customSourceNames),
      fullLabel: GoStreamSourceId.fullLabel(s.pvwSrc),
      borderColor: BroadcastColors.pvwGreen,
      state: s,
      isProgram: false,
    );
    final pgmBox = _MonitorViewport(
      title: s.ftbActive ? 'PROGRAM • FADE TO BLACK' : 'PROGRAM (ON AIR)',
      sourceLabel: GoStreamSourceId.shortLabel(s.pgmSrc, s.customSourceNames),
      fullLabel: GoStreamSourceId.fullLabel(s.pgmSrc),
      borderColor: BroadcastColors.pgmRed,
      state: s,
      isProgram: true,
    );

    return Row(
      children: <Widget>[
        Expanded(child: pvwFirst ? pgmBox : pvwBox),
        const SizedBox(width: 10),
        Expanded(child: pvwFirst ? pvwBox : pgmBox),
      ],
    );
  }

  Widget _buildProgramPreviewBuses(GoStreamState s) {
    final sources = s.inputSources;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: BroadcastColors.bgPanel,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: BroadcastColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          // Next Transition & Quick Keyers Strip
          const SectionHeader(
            title: 'Next Transition & Layer On-Air',
            icon: Icons.layers_rounded,
            accent: BroadcastColors.keyAmber,
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              SizedBox(
                width: 78,
                child: BroadcastPushButton(
                  label: 'BKGD',
                  subLabel: 'TIE',
                  height: 44,
                  compact: true,
                  active: s.nextBkgd,
                  activeColor: BroadcastColors.keyAmber,
                  onTap: () => controller.toggleNextTransitionLayer('BKGD'),
                ),
              ),
              SizedBox(
                width: 78,
                child: BroadcastPushButton(
                  label: 'KEY 1',
                  subLabel: 'TIE',
                  height: 44,
                  compact: true,
                  active: s.nextKey1,
                  activeColor: BroadcastColors.keyAmber,
                  onTap: () => controller.toggleNextTransitionLayer('KEY'),
                ),
              ),
              SizedBox(
                width: 78,
                child: BroadcastPushButton(
                  label: 'DSK 1',
                  subLabel: 'TIE',
                  height: 44,
                  compact: true,
                  active: s.nextDsk1,
                  activeColor: BroadcastColors.keyAmber,
                  onTap: () => controller.toggleNextTransitionLayer('DSK'),
                ),
              ),
              SizedBox(
                width: 96,
                child: BroadcastPushButton(
                  label: 'KEY ON AIR',
                  subLabel: s.uskSlots.first.keyTypeName,
                  height: 44,
                  compact: true,
                  active: s.uskSlots.first.onAir,
                  activeColor: BroadcastColors.pgmRed,
                  onTap: () =>
                      controller.setUskOnAir(0, !s.uskSlots.first.onAir),
                ),
              ),
              SizedBox(
                width: 96,
                child: BroadcastPushButton(
                  label: 'DSK ON AIR',
                  subLabel: GoStreamSourceId.shortLabel(
                    s.dskSlots.first.fillSource,
                  ),
                  height: 44,
                  compact: true,
                  active: s.dskSlots.first.onAir,
                  activeColor: BroadcastColors.pgmRed,
                  onTap: () =>
                      controller.updateDsk(0, onAir: !s.dskSlots.first.onAir),
                ),
              ),
              SizedBox(
                width: 92,
                child: BroadcastPushButton(
                  label: 'S/SRC',
                  subLabel: s.multiSourceEnabled ? 'ACTIVE' : 'MULTI',
                  height: 44,
                  compact: true,
                  active: s.multiSourceEnabled,
                  activeColor: BroadcastColors.accentCyan,
                  onTap: () => controller.updateMultiSource(
                    enabled: !s.multiSourceEnabled,
                  ),
                ),
              ),
            ],
          ),
          const Divider(height: 22),

          // PROGRAM BUS (RED)
          const SectionHeader(
            title: 'Program Bus (PGM • Live On Air)',
            icon: Icons.sensors_rounded,
            accent: BroadcastColors.pgmRed,
          ),
          const SizedBox(height: 8),
          _buildSourceButtonGrid(
            sources: sources,
            selectedSource: s.pgmSrc,
            activeColor: BroadcastColors.pgmRed,
            customNames: s.customSourceNames,
            onSelect: (int id) => controller.selectPgm(id),
          ),

          const SizedBox(height: 14),
          // PREVIEW BUS (GREEN)
          const SectionHeader(
            title: 'Preview Bus (PVW • Next Standby)',
            icon: Icons.preview_rounded,
            accent: BroadcastColors.pvwGreen,
          ),
          const SizedBox(height: 8),
          _buildSourceButtonGrid(
            sources: sources,
            selectedSource: s.pvwSrc,
            activeColor: BroadcastColors.pvwGreen,
            customNames: s.customSourceNames,
            onSelect: (int id) => controller.selectPvw(id),
          ),
        ],
      ),
    );
  }

  Widget _buildSourceButtonGrid({
    required List<int> sources,
    required int selectedSource,
    required Color activeColor,
    required Map<int, String> customNames,
    required ValueChanged<int> onSelect,
  }) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints box) {
        final cols = box.maxWidth >= 620 ? 6 : (box.maxWidth >= 420 ? 4 : 3);
        const spacing = 8.0;
        final itemWidth = (box.maxWidth - (spacing * (cols - 1))) / cols;
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: sources.map((int id) {
            final shortName = GoStreamSourceId.shortLabel(id, customNames);
            final defaultShort = GoStreamSourceId.shortLabel(id);
            return SizedBox(
              width: itemWidth,
              child: BroadcastPushButton(
                label: shortName,
                subLabel: shortName != defaultShort ? defaultShort : null,
                height: 52,
                active: selectedSource == id,
                activeColor: activeColor,
                onTap: () => onSelect(id),
              ),
            );
          }).toList(),
        );
      },
    );
  }

  Widget _buildTransitionBlock(GoStreamState s) {
    final activeRate = s.transitionStyle == 0
        ? s.mixRate
        : (s.transitionStyle == 1 ? s.dipRate : s.wipeRate);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: BroadcastColors.bgPanel,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: BroadcastColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          const SectionHeader(
            title: 'Transition & T-Bar Control',
            icon: Icons.swap_horiz_rounded,
          ),
          const SizedBox(height: 10),

          // Transition Style Buttons: MIX / DIP / WIPE / PREV
          Row(
            children: <Widget>[
              Expanded(
                child: BroadcastPushButton(
                  label: 'MIX',
                  height: 44,
                  compact: true,
                  active: s.transitionStyle == 0,
                  activeColor: BroadcastColors.keyAmber,
                  onTap: () => controller.setTransitionStyle(0),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: BroadcastPushButton(
                  label: 'DIP',
                  height: 44,
                  compact: true,
                  active: s.transitionStyle == 1,
                  activeColor: BroadcastColors.keyAmber,
                  onTap: () => controller.setTransitionStyle(1),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: BroadcastPushButton(
                  label: 'WIPE',
                  height: 44,
                  compact: true,
                  active: s.transitionStyle == 2,
                  activeColor: BroadcastColors.keyAmber,
                  onTap: () => controller.setTransitionStyle(2),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: BroadcastPushButton(
                  label: 'PREV',
                  height: 44,
                  compact: true,
                  active: s.prevTransition,
                  activeColor: BroadcastColors.pvwGreen,
                  onTap: () => controller.togglePreviewTransition(),
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),
          // T-Bar Fader + CUT / AUTO / FTB Hardware Buttons
          Row(
            children: <Widget>[
              // Interactive Vertical T-Bar Fader
              Container(
                width: 76,
                height: 186,
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: BroadcastColors.bgDeep,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: BroadcastColors.border),
                ),
                child: Column(
                  children: <Widget>[
                    Text(
                      'T-BAR',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: s.inTransition
                            ? BroadcastColors.pgmRed
                            : BroadcastColors.textMuted,
                      ),
                    ),
                    Expanded(
                      child: RotatedBox(
                        quarterTurns: 1,
                        child: SliderTheme(
                          data: SliderThemeData(
                            trackHeight: 10,
                            activeTrackColor: BroadcastColors.pgmRed,
                            inactiveTrackColor: BroadcastColors.bgElevated,
                            thumbColor: BroadcastColors.accentCyan,
                            thumbShape: const RoundSliderThumbShape(
                              enabledThumbRadius: 11,
                            ),
                          ),
                          child: Slider(
                            value: s.tBarPosition.clamp(0.0, 1.0),
                            min: 0.0,
                            max: 1.0,
                            onChanged: (double v) =>
                                controller.setTBarPosition(v),
                          ),
                        ),
                      ),
                    ),
                    Text(
                      '${(s.tBarPosition * 100).round()}%',
                      style: const TextStyle(
                        fontSize: 11,
                        fontFamily: 'monospace',
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),

              // Big CUT, AUTO, FTB buttons + Rate quick presets
              Expanded(
                child: Column(
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: BroadcastPushButton(
                            label: 'CUT',
                            subLabel: 'INSTANT',
                            height: 62,
                            active: false,
                            activeColor: Colors.white,
                            onTap: () => controller.performCut(),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: BroadcastPushButton(
                            label: 'AUTO',
                            subLabel: '${activeRate.toStringAsFixed(1)}s',
                            height: 62,
                            active: s.inTransition,
                            activeColor: BroadcastColors.pgmRed,
                            onTap: () => controller.performAuto(),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    BroadcastPushButton(
                      label: s.ftbActive
                          ? 'FTB • ON BLACK!'
                          : 'FTB (FADE TO BLACK)',
                      subLabel:
                          'Rate ${s.ftbRate.toStringAsFixed(1)}s • AFV ${s.ftbAfv ? "ON" : "OFF"}',
                      height: 50,
                      active: s.ftbActive,
                      activeColor: BroadcastColors.pgmRed,
                      onTap: () => controller.toggleFtb(),
                    ),
                    const SizedBox(height: 10),
                    // Quick Transition Duration Pills
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <double>[0.5, 1.0, 1.5, 2.0, 3.0].map((
                        double r,
                      ) {
                        final selected = (activeRate - r).abs() < 0.1;
                        return Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 2),
                            child: InkWell(
                              onTap: () => controller.setTransitionRate(r),
                              borderRadius: BorderRadius.circular(6),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: selected
                                      ? BroadcastColors.accentCyan.withValues(
                                          alpha: 0.22,
                                        )
                                      : BroadcastColors.bgDeep,
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: selected
                                        ? BroadcastColors.accentCyan
                                        : BroadcastColors.border,
                                  ),
                                ),
                                child: Text(
                                  '${r}s',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: selected
                                        ? BroadcastColors.accentCyan
                                        : BroadcastColors.textMuted,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTransitionParametersCard(GoStreamState s) {
    final activeRate = s.transitionStyle == 0
        ? s.mixRate
        : (s.transitionStyle == 1 ? s.dipRate : s.wipeRate);
    final styleTitle = s.transitionStyle == 0
        ? 'Mix Transition Inspector'
        : (s.transitionStyle == 1
              ? 'Dip Transition Inspector'
              : 'Wipe Transition & Pattern Inspector');

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: BroadcastColors.bgPanel,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: BroadcastColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SectionHeader(
            title: '$styleTitle & FTB Settings',
            icon: Icons.tune_rounded,
          ),
          const SizedBox(height: 8),
          LabeledSliderRow(
            label: 'Transition Rate',
            value: activeRate,
            min: 0.5,
            max: 8.0,
            divisions: 15,
            valueText: '${activeRate.toStringAsFixed(1)} s',
            onChanged: (double v) => controller.setTransitionRate(v),
          ),

          if (s.transitionStyle == 1) ...<Widget>[
            const SizedBox(height: 6),
            Row(
              children: <Widget>[
                const SizedBox(
                  width: 96,
                  child: Text(
                    'Dip Fill Source',
                    style: TextStyle(
                      fontSize: 12,
                      color: BroadcastColors.textMuted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Expanded(
                  child: DropdownButtonFormField<int>(
                    initialValue: s.inputSources.contains(s.dipFillSource)
                        ? s.dipFillSource
                        : GoStreamSourceId.color1,
                    isDense: true,
                    items: s.inputSources
                        .map(
                          (int id) => DropdownMenuItem<int>(
                            value: id,
                            child: Text(GoStreamSourceId.fullLabel(id)),
                          ),
                        )
                        .toList(),
                    onChanged: (int? v) {
                      if (v != null) controller.setDipFillSource(v);
                    },
                  ),
                ),
              ],
            ),
          ],

          if (s.transitionStyle == 2) ...<Widget>[
            const SizedBox(height: 8),
            const Text(
              '18 Wipe Patterns (OSEE GoStream Desktop):',
              style: TextStyle(
                fontSize: 11.5,
                color: BroadcastColors.textMuted,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: List<Widget>.generate(kWipePatternNames.length, (
                int i,
              ) {
                final selected = s.wipePatternIndex == i;
                return ChoiceChip(
                  label: Text(
                    kWipePatternNames[i],
                    style: const TextStyle(fontSize: 11),
                  ),
                  selected: selected,
                  selectedColor: BroadcastColors.accentCyan.withValues(
                    alpha: 0.25,
                  ),
                  onSelected: (_) => controller.setWipeParameters(pattern: i),
                );
              }),
            ),
            const SizedBox(height: 8),
            Row(
              children: <Widget>[
                const Text(
                  'Wipe Direction: ',
                  style: TextStyle(
                    fontSize: 12,
                    color: BroadcastColors.textMuted,
                  ),
                ),
                const SizedBox(width: 8),
                SegmentedButton<int>(
                  segments: const <ButtonSegment<int>>[
                    ButtonSegment<int>(value: 0, label: Text('Normal')),
                    ButtonSegment<int>(value: 1, label: Text('Inverse')),
                  ],
                  selected: <int>{s.wipeDirection},
                  onSelectionChanged: (Set<int> val) =>
                      controller.setWipeParameters(direction: val.first),
                ),
              ],
            ),
            LabeledSliderRow(
              label: 'Softness',
              value: s.wipeSoftness,
              min: 0,
              max: 100,
              valueText: '${s.wipeSoftness.round()}%',
              onChanged: (double v) =>
                  controller.setWipeParameters(softness: v),
            ),
            LabeledSliderRow(
              label: 'Border Width',
              value: s.wipeBorderWidth,
              min: 0,
              max: 100,
              valueText: '${s.wipeBorderWidth.round()}',
              onChanged: (double v) => controller.setWipeParameters(border: v),
            ),
            LabeledSliderRow(
              label: 'Symmetry',
              value: s.wipeSymmetry,
              min: 0,
              max: 100,
              valueText: '${s.wipeSymmetry.round()}%',
              onChanged: (double v) =>
                  controller.setWipeParameters(symmetry: v),
            ),
            LabeledSliderRow(
              label: 'Wipe X Pos',
              value: s.wipeX,
              min: -16.0,
              max: 16.0,
              valueText: s.wipeX.toStringAsFixed(1),
              onChanged: (double v) => controller.setWipeParameters(x: v),
            ),
            LabeledSliderRow(
              label: 'Wipe Y Pos',
              value: s.wipeY,
              min: -9.0,
              max: 9.0,
              valueText: s.wipeY.toStringAsFixed(1),
              onChanged: (double v) => controller.setWipeParameters(y: v),
            ),
          ],

          const Divider(height: 18),
          Row(
            children: <Widget>[
              Expanded(
                child: LabeledSliderRow(
                  label: 'FTB Rate',
                  value: s.ftbRate,
                  min: 0.5,
                  max: 8.0,
                  divisions: 15,
                  valueText: '${s.ftbRate.toStringAsFixed(1)} s',
                  onChanged: (double v) => controller.setFtbConfig(rate: v),
                ),
              ),
              const SizedBox(width: 12),
              FilterChip(
                label: const Text('FTB Audio Follow (AFV)'),
                selected: s.ftbAfv,
                onSelected: (bool val) => controller.setFtbConfig(afv: val),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _MonitorViewport extends StatelessWidget {
  final String title;
  final String sourceLabel;
  final String fullLabel;
  final Color borderColor;
  final GoStreamState state;
  final bool isProgram;

  const _MonitorViewport({
    required this.title,
    required this.sourceLabel,
    required this.fullLabel,
    required this.borderColor,
    required this.state,
    required this.isProgram,
  });

  @override
  Widget build(BuildContext context) {
    final usk = state.uskSlots.first;
    final showUsk = isProgram ? usk.onAir : (usk.enabled || state.nextKey1);
    final dsk = state.dskSlots.first;
    final showDsk = isProgram ? dsk.onAir : (dsk.enabled || state.nextDsk1);
    final srcId = isProgram ? state.pgmSrc : state.pvwSrc;
    final showMulti =
        srcId == GoStreamSourceId.multiSource ||
        (isProgram &&
            state.multiSourceEnabled &&
            srcId == GoStreamSourceId.multiSource);

    return AspectRatio(
      aspectRatio: 16 / 8.2,
      child: Container(
        decoration: BoxDecoration(
          color: (isProgram && state.ftbActive)
              ? Colors.black
              : const Color(0xFF0F1520),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: borderColor, width: 2),
        ),
        child: Stack(
          children: <Widget>[
            // Safe area guide if enabled
            if (state.multiviewSafeMarker)
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.10),
                      ),
                    ),
                  ),
                ),
              ),

            // Center main feed representation
            if (!(isProgram && state.ftbActive))
              Center(
                child: showMulti
                    ? Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 20,
                          vertical: 22,
                        ),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: Container(
                                margin: const EdgeInsets.only(right: 4),
                                decoration: BoxDecoration(
                                  color: BroadcastColors.bgElevated,
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(
                                    color: BroadcastColors.accentCyan,
                                  ),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  GoStreamSourceId.shortLabel(
                                    state.multiSourceWindows[0].sourceId,
                                    state.customSourceNames,
                                  ),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ),
                            Expanded(
                              child: Container(
                                margin: const EdgeInsets.only(left: 4),
                                decoration: BoxDecoration(
                                  color: BroadcastColors.bgElevated,
                                  borderRadius: BorderRadius.circular(4),
                                  border: Border.all(
                                    color: BroadcastColors.accentCyan,
                                  ),
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  GoStreamSourceId.shortLabel(
                                    state.multiSourceWindows[1].sourceId,
                                    state.customSourceNames,
                                  ),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      )
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Text(
                            sourceLabel,
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w900,
                              color: borderColor,
                              letterSpacing: 1.0,
                            ),
                          ),
                          Text(
                            fullLabel,
                            style: const TextStyle(
                              fontSize: 10.5,
                              color: BroadcastColors.textMuted,
                            ),
                          ),
                        ],
                      ),
              ),

            // Simulated PIP / USK box overlay
            if (showUsk && !(isProgram && state.ftbActive))
              Align(
                alignment: Alignment(
                  (usk.pipX / 16.0).clamp(-1.0, 1.0),
                  (-usk.pipY / 9.0).clamp(-1.0, 1.0),
                ),
                child: FractionallySizedBox(
                  widthFactor: (usk.pipSize / 100.0).clamp(0.18, 0.65),
                  heightFactor: (usk.pipSize / 100.0).clamp(0.18, 0.65),
                  child: Container(
                    decoration: BoxDecoration(
                      color: const Color(0xCC1E293B),
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(
                        color: usk.pipBorderEnabled
                            ? HSVColor.fromAHSV(
                                1.0,
                                usk.pipBorderHue.clamp(0, 359),
                                (usk.pipBorderSaturation / 100).clamp(0, 1),
                                (usk.pipBorderBrightness / 100).clamp(0, 1),
                              ).toColor()
                            : BroadcastColors.keyAmber,
                        width: 1.5,
                      ),
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      '${usk.keyTypeName}: ${GoStreamSourceId.shortLabel(usk.keyType == 3 ? usk.pipFillSource : (usk.keyType == 1 ? usk.chromaFillSource : usk.lumaFillSource))}',
                      style: const TextStyle(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ),
              ),

            // Simulated DSK Lower-Third bar
            if (showDsk && !(isProgram && state.ftbActive))
              Positioned(
                left: 14,
                right: 40,
                bottom: 8,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: BroadcastColors.keyAmber.withValues(alpha: 0.85),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    'DSK 1: ${GoStreamSourceId.shortLabel(dsk.fillSource)}',
                    style: const TextStyle(
                      color: Colors.black,
                      fontSize: 9.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ),

            // Top UMD Tally Header Badge
            Positioned(
              top: 6,
              left: 8,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: borderColor,
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 9.5,
                    fontWeight: FontWeight.w900,
                    color: isProgram ? Colors.white : Colors.black,
                  ),
                ),
              ),
            ),

            // Live Audio Meter Overlay on right edge
            if (state.multiviewMetersEnabled && isProgram)
              Positioned(
                top: 8,
                bottom: 8,
                right: 6,
                child: _MiniStereoVuBar(
                  leftDb:
                      state.audioChannels[GoStreamSourceId.pgm]?.meterLeftDb ??
                      -60,
                  rightDb:
                      state.audioChannels[GoStreamSourceId.pgm]?.meterRightDb ??
                      -60,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _MiniStereoVuBar extends StatelessWidget {
  final double leftDb;
  final double rightDb;

  const _MiniStereoVuBar({required this.leftDb, required this.rightDb});

  @override
  Widget build(BuildContext context) {
    double norm(double db) => ((db + 60.0) / 60.0).clamp(0.03, 1.0);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        _bar(norm(leftDb)),
        const SizedBox(width: 2),
        _bar(norm(rightDb)),
      ],
    );
  }

  Widget _bar(double pct) {
    return Container(
      width: 4,
      decoration: BoxDecoration(
        color: Colors.black54,
        borderRadius: BorderRadius.circular(2),
      ),
      alignment: Alignment.bottomCenter,
      child: FractionallySizedBox(
        heightFactor: pct,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(2),
            gradient: const LinearGradient(
              begin: Alignment.bottomCenter,
              end: Alignment.topCenter,
              colors: <Color>[
                BroadcastColors.pvwGreen,
                BroadcastColors.keyAmber,
                BroadcastColors.pgmRed,
              ],
            ),
          ),
        ),
      ),
    );
  }
}
