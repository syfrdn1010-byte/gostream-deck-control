import 'package:material_ui/material_ui.dart';

import '../../controllers/gostream_controller.dart';
import '../../models/gostream_state.dart';
import '../../protocol/gostream_constants.dart';
import '../theme/broadcast_theme.dart';

class AudioMixerTab extends StatelessWidget {
  final GoStreamController controller;

  const AudioMixerTab({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final s = controller.state;
    final orderedChannels = <int>[
      GoStreamSourceId.mic1,
      GoStreamSourceId.mic2,
      GoStreamSourceId.in1,
      GoStreamSourceId.in2,
      GoStreamSourceId.in3,
      GoStreamSourceId.in4,
      if (s.deviceModel == GoStreamModelType.duet8Iso) ...<int>[
        GoStreamSourceId.in5,
        GoStreamSourceId.in6,
        GoStreamSourceId.in7,
        GoStreamSourceId.in8,
      ],
      GoStreamSourceId.aux1,
      GoStreamSourceId.pgm,
    ].where((int id) => s.audioChannels.containsKey(id)).toList();

    return SingleChildScrollView(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // 1. Master Audio Strip & Headphone Monitor Bar
          _buildMasterMonitorHeader(s),
          const SizedBox(height: 12),

          // 2. Horizontal Scrollable Broadcast Mixing Console Strips
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: BroadcastColors.bgPanel,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: BroadcastColors.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                const SectionHeader(
                  title: 'Audio Mixing Console (Fader, AFV, Pan, DSP & Sync Delay)',
                  icon: Icons.equalizer_rounded,
                  accent: BroadcastColors.pvwGreen,
                ),
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: orderedChannels
                        .map(
                          (int id) => Padding(
                            padding: const EdgeInsets.only(right: 10),
                            child: _AudioChannelStrip(
                              channel: s.audioChannels[id]!,
                              customNames: s.customSourceNames,
                              controller: controller,
                              onOpenDsp: () => _showChannelDspSheet(
                                context,
                                s.audioChannels[id]!,
                              ),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),
          // 3. Voice-Activated Podcast Auto Camera Switching Panel
          _buildAutoSwitchingCard(s),
        ],
      ),
    );
  }

  Widget _buildMasterMonitorHeader(GoStreamState s) {
    final monitorChoices = <int>[
      GoStreamSourceId.pgm,
      GoStreamSourceId.mic1,
      GoStreamSourceId.mic2,
      GoStreamSourceId.in1,
      GoStreamSourceId.in2,
      GoStreamSourceId.in3,
      GoStreamSourceId.in4,
      GoStreamSourceId.aux1,
    ];

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: BroadcastColors.bgPanel,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: BroadcastColors.border),
      ),
      child: Wrap(
        spacing: 16,
        runSpacing: 10,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: <Widget>[
          Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Icon(
                Icons.headphones_rounded,
                size: 18,
                color: BroadcastColors.accentCyan,
              ),
              const SizedBox(width: 6),
              const Text(
                'Headphone Monitor:',
                style: TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 145,
                child: DropdownButtonFormField<int>(
                  initialValue: monitorChoices.contains(s.headphoneSource)
                      ? s.headphoneSource
                      : GoStreamSourceId.pgm,
                  isExpanded: true,
                  isDense: true,
                  items: monitorChoices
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
                    if (v != null) {
                      controller.setAudioMasterConfig(headphoneSource: v);
                    }
                  },
                ),
              ),
            ],
          ),
          SizedBox(
            width: 240,
            child: Row(
              children: <Widget>[
                const Text(
                  'Vol',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: BroadcastColors.textMuted,
                  ),
                ),
                Expanded(
                  child: Slider(
                    value: s.headphoneLevelDb.clamp(-31.0, 0.0),
                    min: -31.0,
                    max: 0.0,
                    onChanged: (double v) =>
                        controller.setAudioMasterConfig(headphoneDb: v),
                  ),
                ),
                Text(
                  '${s.headphoneLevelDb.round()} dB',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontFamily: 'monospace',
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          SegmentedButton<int>(
            segments: const <ButtonSegment<int>>[
              ButtonSegment<int>(value: 0, label: Text('AFV Hard Cut')),
              ButtonSegment<int>(value: 1, label: Text('AFV Fade w/ Effect')),
            ],
            selected: <int>{s.audioSwitchFadeType},
            onSelectionChanged: (Set<int> v) =>
                controller.setAudioMasterConfig(fadeSwitchType: v.first),
          ),
        ],
      ),
    );
  }

  Widget _buildAutoSwitchingCard(GoStreamState s) {
    final audioOpts = <int>[
      GoStreamSourceId.mic1,
      GoStreamSourceId.mic2,
      GoStreamSourceId.in1,
      GoStreamSourceId.in2,
      GoStreamSourceId.in3,
      GoStreamSourceId.in4,
    ];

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
          SectionHeader(
            title: 'Auto Switching (Podcast Voice-Activated Camera Cut)',
            icon: Icons.record_voice_over_rounded,
            accent: BroadcastColors.keyAmber,
            trailing: Switch.adaptive(
              value: s.autoSwitchingEnabled,
              activeThumbColor: BroadcastColors.keyAmber,
              onChanged: (bool v) => controller.updateAutoSwitching(enabled: v),
            ),
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 14,
            runSpacing: 12,
            children: <Widget>[
              // Speaker A
              SizedBox(
                width: 310,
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
                      const Text(
                        'Host / Speaker A',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: BroadcastColors.accentCyan,
                        ),
                      ),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<int>(
                        initialValue: audioOpts.contains(s.autoAudioASource)
                            ? s.autoAudioASource
                            : GoStreamSourceId.mic1,
                        isExpanded: true,
                        isDense: true,
                        decoration: const InputDecoration(
                          labelText: 'Audio Trigger A',
                        ),
                        items: audioOpts
                            .map(
                              (int id) => DropdownMenuItem<int>(
                                value: id,
                                child: Text(GoStreamSourceId.fullLabel(id)),
                              ),
                            )
                            .toList(),
                        onChanged: (int? v) {
                          if (v != null) {
                            controller.updateAutoSwitching(audioA: v);
                          }
                        },
                      ),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<int>(
                        initialValue: s.inputSources.contains(s.autoVideoAMap)
                            ? s.autoVideoAMap
                            : GoStreamSourceId.in1,
                        isExpanded: true,
                        isDense: true,
                        decoration: const InputDecoration(
                          labelText: 'Camera Shot A',
                        ),
                        items: s.inputSources
                            .map(
                              (int id) => DropdownMenuItem<int>(
                                value: id,
                                child: Text(GoStreamSourceId.fullLabel(id)),
                              ),
                            )
                            .toList(),
                        onChanged: (int? v) {
                          if (v != null) {
                            controller.updateAutoSwitching(videoA: v);
                          }
                        },
                      ),
                      LabeledSliderRow(
                        label: 'Threshold A',
                        value: s.autoAudioAThreshold,
                        min: -50,
                        max: 0,
                        valueText: '${s.autoAudioAThreshold.round()} dB',
                        onChanged: (double v) =>
                            controller.updateAutoSwitching(threshA: v),
                      ),
                    ],
                  ),
                ),
              ),

              // Speaker B
              SizedBox(
                width: 310,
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
                      const Text(
                        'Guest / Speaker B',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: BroadcastColors.pvwGreen,
                        ),
                      ),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<int>(
                        initialValue: audioOpts.contains(s.autoAudioBSource)
                            ? s.autoAudioBSource
                            : GoStreamSourceId.mic2,
                        isExpanded: true,
                        isDense: true,
                        decoration: const InputDecoration(
                          labelText: 'Audio Trigger B',
                        ),
                        items: audioOpts
                            .map(
                              (int id) => DropdownMenuItem<int>(
                                value: id,
                                child: Text(GoStreamSourceId.fullLabel(id)),
                              ),
                            )
                            .toList(),
                        onChanged: (int? v) {
                          if (v != null) {
                            controller.updateAutoSwitching(audioB: v);
                          }
                        },
                      ),
                      const SizedBox(height: 8),
                      DropdownButtonFormField<int>(
                        initialValue: s.inputSources.contains(s.autoVideoBMap)
                            ? s.autoVideoBMap
                            : GoStreamSourceId.in2,
                        isExpanded: true,
                        isDense: true,
                        decoration: const InputDecoration(
                          labelText: 'Camera Shot B',
                        ),
                        items: s.inputSources
                            .map(
                              (int id) => DropdownMenuItem<int>(
                                value: id,
                                child: Text(GoStreamSourceId.fullLabel(id)),
                              ),
                            )
                            .toList(),
                        onChanged: (int? v) {
                          if (v != null) {
                            controller.updateAutoSwitching(videoB: v);
                          }
                        },
                      ),
                      LabeledSliderRow(
                        label: 'Threshold B',
                        value: s.autoAudioBThreshold,
                        min: -50,
                        max: 0,
                        valueText: '${s.autoAudioBThreshold.round()} dB',
                        onChanged: (double v) =>
                            controller.updateAutoSwitching(threshB: v),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 16,
            runSpacing: 10,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              SizedBox(
                width: 240,
                child: DropdownButtonFormField<int>(
                  initialValue: s.inputSources.contains(s.autoVideoABMap)
                      ? s.autoVideoABMap
                      : GoStreamSourceId.multiSource,
                  isExpanded: true,
                  isDense: true,
                  decoration: const InputDecoration(
                    labelText: 'Both Speaking (A + B Wide / S-SRC)',
                  ),
                  items: s.inputSources
                      .map(
                        (int id) => DropdownMenuItem<int>(
                          value: id,
                          child: Text(GoStreamSourceId.fullLabel(id)),
                        ),
                      )
                      .toList(),
                  onChanged: (int? v) {
                    if (v != null) controller.updateAutoSwitching(videoAB: v);
                  },
                ),
              ),
              SegmentedButton<int>(
                segments: const <ButtonSegment<int>>[
                  ButtonSegment<int>(value: 0, label: Text('Fast')),
                  ButtonSegment<int>(value: 1, label: Text('Normal')),
                  ButtonSegment<int>(value: 2, label: Text('Slow')),
                ],
                selected: <int>{s.autoPeriod},
                onSelectionChanged: (Set<int> v) =>
                    controller.updateAutoSwitching(period: v.first),
              ),
              SegmentedButton<int>(
                segments: const <ButtonSegment<int>>[
                  ButtonSegment<int>(value: 0, label: Text('Prio A')),
                  ButtonSegment<int>(value: 1, label: Text('Balance')),
                  ButtonSegment<int>(value: 2, label: Text('Prio B')),
                ],
                selected: <int>{s.autoPriority},
                onSelectionChanged: (Set<int> v) =>
                    controller.updateAutoSwitching(priority: v.first),
              ),
            ],
          ),
        ],
      ),
    );
  }

  void _showChannelDspSheet(BuildContext context, AudioChannelState ch) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: BroadcastColors.bgPanel,
      builder: (BuildContext ctx) {
        return ListenableBuilder(
          listenable: controller,
          builder: (BuildContext context, _) {
            return Padding(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 28),
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    SectionHeader(
                      title:
                          'DSP & Input Settings • ${GoStreamSourceId.fullLabel(ch.sourceId)}',
                      icon: Icons.graphic_eq_rounded,
                    ),
                    const SizedBox(height: 12),
                    LabeledSliderRow(
                      label: 'Stereo Pan',
                      value: ch.pan,
                      min: -100,
                      max: 100,
                      valueText: ch.pan.round() == 0
                          ? 'C'
                          : (ch.pan < 0
                                ? 'L${(-ch.pan).round()}'
                                : 'R${ch.pan.round()}'),
                      onChanged: (double v) =>
                          controller.updateAudioChannel(ch.sourceId, pan: v),
                    ),
                    if (ch.isMic) ...<Widget>[
                      const SizedBox(height: 8),
                      DropdownButtonFormField<int>(
                        initialValue: ch.micTypeIndex.clamp(
                          0,
                          ch.micTypeOptions.length - 1,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Mic / Line / 48V Phantom Input Type',
                          isDense: true,
                        ),
                        items: List<DropdownMenuItem<int>>.generate(
                          ch.micTypeOptions.length,
                          (int i) => DropdownMenuItem<int>(
                            value: i,
                            child: Text(ch.micTypeOptions[i]),
                          ),
                        ),
                        onChanged: (int? v) {
                          if (v != null) {
                            controller.updateAudioChannel(
                              ch.sourceId,
                              micType: v,
                            );
                          }
                        },
                      ),
                      LabeledSliderRow(
                        label: 'Analog Gain',
                        value: ch.micInputGainDb,
                        min: -75,
                        max: 6,
                        valueText: '${ch.micInputGainDb.toStringAsFixed(1)} dB',
                        onChanged: (double v) => controller.updateAudioChannel(
                          ch.sourceId,
                          micInputGain: v,
                        ),
                      ),
                      LabeledSliderRow(
                        label: 'Sync Delay',
                        value: ch.delayMs.toDouble(),
                        min: 0,
                        max: 500,
                        divisions: 50,
                        valueText: '${ch.delayMs} ms',
                        onChanged: (double v) => controller.updateAudioChannel(
                          ch.sourceId,
                          delayMs: v.round(),
                        ),
                      ),
                    ],
                    const Divider(),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        FilterChip(
                          label: const Text('Low Cut (HPF)'),
                          selected: ch.hpfEnable,
                          onSelected: (bool v) => controller.updateAudioChannel(
                            ch.sourceId,
                            hpf: v,
                          ),
                        ),
                        FilterChip(
                          label: const Text('Noise Gate'),
                          selected: ch.noiseGateEnable,
                          onSelected: (bool v) => controller.updateAudioChannel(
                            ch.sourceId,
                            noiseGate: v,
                          ),
                        ),
                        FilterChip(
                          label: const Text('Compressor'),
                          selected: ch.compressorEnable,
                          onSelected: (bool v) => controller.updateAudioChannel(
                            ch.sourceId,
                            compressor: v,
                          ),
                        ),
                        FilterChip(
                          label: const Text('Equalizer (EQ)'),
                          selected: ch.eqEnable,
                          onSelected: (bool v) =>
                              controller.updateAudioChannel(ch.sourceId, eq: v),
                        ),
                        if (ch.isMaster)
                          FilterChip(
                            label: const Text('PGM Peak Limiter'),
                            selected: ch.limiterEnable,
                            onSelected: (bool v) => controller
                                .updateAudioChannel(ch.sourceId, limiter: v),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _AudioChannelStrip extends StatelessWidget {
  final AudioChannelState channel;
  final Map<int, String> customNames;
  final GoStreamController controller;
  final VoidCallback onOpenDsp;

  const _AudioChannelStrip({
    required this.channel,
    required this.customNames,
    required this.controller,
    required this.onOpenDsp,
  });

  @override
  Widget build(BuildContext context) {
    final name = GoStreamSourceId.shortLabel(channel.sourceId, customNames);
    double normMeter(double db) => ((db + 60.0) / 60.0).clamp(0.02, 1.0);

    return Container(
      width: 112,
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: channel.isMaster
            ? const Color(0xFF211722)
            : BroadcastColors.bgCard,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: channel.isMaster
              ? BroadcastColors.pgmRed.withValues(alpha: 0.6)
              : BroadcastColors.border,
        ),
      ),
      child: Column(
        children: <Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Expanded(
                child: Text(
                  name,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 12,
                    color: channel.isMaster
                        ? BroadcastColors.pgmRed
                        : BroadcastColors.textPrimary,
                  ),
                ),
              ),
              InkWell(
                onTap: onOpenDsp,
                child: const Icon(
                  Icons.tune_rounded,
                  size: 16,
                  color: BroadcastColors.accentCyan,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),

          // ON / AFV / OFF Mode Selector (AFV illuminates green per OSEE FW v2.4!)
          if (!channel.isMaster)
            Row(
              children: <Widget>[
                Expanded(
                  child: _miniModeBtn(
                    label: 'ON',
                    selected: channel.enableMode == 1,
                    color: BroadcastColors.pgmRed,
                    onTap: () => controller.updateAudioChannel(
                      channel.sourceId,
                      enableMode: channel.enableMode == 1 ? 0 : 1,
                    ),
                  ),
                ),
                if (!channel.isMic) ...<Widget>[
                  const SizedBox(width: 4),
                  Expanded(
                    child: _miniModeBtn(
                      label: 'AFV',
                      selected: channel.enableMode == 2,
                      color: BroadcastColors.pvwGreen,
                      onTap: () => controller.updateAudioChannel(
                        channel.sourceId,
                        enableMode: channel.enableMode == 2 ? 0 : 2,
                      ),
                    ),
                  ),
                ],
              ],
            )
          else
            _miniModeBtn(
              label: channel.limiterEnable ? 'MASTER • LIM' : 'MASTER PGM',
              selected: true,
              color: BroadcastColors.pgmRed,
              onTap: onOpenDsp,
            ),

          const SizedBox(height: 8),
          // Vertical Fader + Dual Stereo Live VU Meter
          SizedBox(
            height: 175,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                // Stereo L/R VU Bars
                _vuColumn(normMeter(channel.meterLeftDb)),
                const SizedBox(width: 3),
                _vuColumn(normMeter(channel.meterRightDb)),
                const SizedBox(width: 4),
                // Vertical dB Slider
                Expanded(
                  child: RotatedBox(
                    quarterTurns: 3,
                    child: Slider(
                      value: channel.faderDb.clamp(-75.0, 10.0),
                      min: -75.0,
                      max: 10.0,
                      onChanged: (double v) => controller.updateAudioChannel(
                        channel.sourceId,
                        faderDb: v,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 4),
          InkWell(
            onTap: () =>
                controller.updateAudioChannel(channel.sourceId, faderDb: 0.0),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
              decoration: BoxDecoration(
                color: BroadcastColors.bgDeep,
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                '${channel.faderDb >= 0 ? "+" : ""}${channel.faderDb.toStringAsFixed(1)} dB',
                style: const TextStyle(
                  fontSize: 11,
                  fontFamily: 'monospace',
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            channel.isMic
                ? '${channel.delayMs}ms • ${channel.hpfEnable ? "HPF" : "FLAT"}'
                : (channel.pan.round() == 0
                      ? 'PAN C'
                      : (channel.pan < 0
                            ? 'PAN L${(-channel.pan).round()}'
                            : 'PAN R${channel.pan.round()}')),
            style: const TextStyle(
              fontSize: 9.5,
              color: BroadcastColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }

  Widget _vuColumn(double factor) {
    return Container(
      width: 6,
      height: double.infinity,
      decoration: BoxDecoration(
        color: BroadcastColors.bgDeep,
        borderRadius: BorderRadius.circular(3),
      ),
      alignment: Alignment.bottomCenter,
      child: FractionallySizedBox(
        heightFactor: factor,
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(3),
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

  Widget _miniModeBtn({
    required String label,
    required bool selected,
    required Color color,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(5),
      child: Container(
        height: 26,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? color : BroadcastColors.bgDeep,
          borderRadius: BorderRadius.circular(5),
          border: Border.all(
            color: selected ? Colors.white70 : BroadcastColors.border,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w900,
            color: selected
                ? (color.computeLuminance() > 0.45
                      ? Colors.black
                      : Colors.white)
                : BroadcastColors.textMuted,
          ),
        ),
      ),
    );
  }
}
