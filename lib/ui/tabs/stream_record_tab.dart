import 'package:material_ui/material_ui.dart';

import '../../controllers/gostream_controller.dart';
import '../../models/gostream_state.dart';
import '../../protocol/gostream_constants.dart';
import '../theme/broadcast_theme.dart';

class StreamRecordTab extends StatefulWidget {
  final GoStreamController controller;

  const StreamRecordTab({super.key, required this.controller});

  @override
  State<StreamRecordTab> createState() => _StreamRecordTabState();
}

class _StreamRecordTabState extends State<StreamRecordTab> {
  final List<bool> _revealKeys = <bool>[false, false, false];

  String _formatDuration(int totalSeconds) {
    final h = (totalSeconds ~/ 3600).toString().padLeft(2, '0');
    final m = ((totalSeconds % 3600) ~/ 60).toString().padLeft(2, '0');
    final s = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.controller.state;
    final ctrl = widget.controller;
    final isLive = s.liveMasterStatus == 1;
    final isRec = s.recordingStatus > 0;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          // 1. Master Live Stream & Master Record Dashboard Header
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: BroadcastColors.bgPanel,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: BroadcastColors.border),
            ),
            child: Wrap(
              spacing: 16,
              runSpacing: 12,
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: <Widget>[
                // Master ON AIR Live Stream control
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    SizedBox(
                      width: 170,
                      child: BroadcastPushButton(
                        label: isLive ? 'ON AIR • STOP LIVE' : 'GO LIVE (RTMP)',
                        subLabel: isLive
                            ? _formatDuration(s.liveDurationSec)
                            : '${s.streams.where((StreamChannelState e) => e.enabled).length} Platform Ready',
                        icon: Icons.wifi_tethering_rounded,
                        height: 62,
                        active: isLive,
                        activeColor: BroadcastColors.pgmRed,
                        onTap: () => ctrl.toggleMasterLiveStream(!isLive),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Text(
                          'Stream Bitrate Quality',
                          style: TextStyle(
                            fontSize: 11.5,
                            color: BroadcastColors.textMuted,
                          ),
                        ),
                        const SizedBox(height: 4),
                        SegmentedButton<int>(
                          segments: const <ButtonSegment<int>>[
                            ButtonSegment<int>(value: 0, label: Text('Low')),
                            ButtonSegment<int>(value: 1, label: Text('Med')),
                            ButtonSegment<int>(value: 2, label: Text('High')),
                          ],
                          selected: <int>{s.liveBitrateQuality.clamp(0, 2)},
                          onSelectionChanged: (Set<int> v) =>
                              ctrl.setStreamBitrateQuality(v.first),
                        ),
                      ],
                    ),
                  ],
                ),

                // Master SD / SSD Recording control
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: <Widget>[
                    SizedBox(
                      width: 160,
                      child: BroadcastPushButton(
                        label: isRec
                            ? (s.recordingStatus == 2
                                  ? 'REC ISO • STOP'
                                  : 'REC PGM • STOP')
                            : 'REC PGM',
                        subLabel: isRec
                            ? _formatDuration(s.recordDurationSec)
                            : 'Free ${s.recordFreeSpaceGb.toStringAsFixed(1)} GB',
                        icon: Icons.fiber_manual_record_rounded,
                        height: 62,
                        active: isRec,
                        activeColor: BroadcastColors.pgmRed,
                        onTap: () =>
                            ctrl.toggleRecording(start: !isRec, iso: false),
                      ),
                    ),
                    if (s.deviceModel ==
                        GoStreamModelType.duet8Iso) ...<Widget>[
                      const SizedBox(width: 10),
                      SizedBox(
                        width: 145,
                        child: BroadcastPushButton(
                          label: 'REC ISO ALL',
                          subLabel:
                              'SSD ${s.isoFreeSpaceGb.toStringAsFixed(0)} GB',
                          icon: Icons.storage_rounded,
                          height: 62,
                          active: s.recordingStatus == 2,
                          activeColor: BroadcastColors.keyAmber,
                          onTap: () => ctrl.toggleRecording(
                            start: s.recordingStatus != 2,
                            iso: true,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),
          // 2. Three Simultaneous RTMP Stream Destinations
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
                  title: 'Multi-Platform RTMP Live Streaming (3 Destinations)',
                  icon: Icons.cloud_upload_rounded,
                ),
                const SizedBox(height: 12),
                ...List<Widget>.generate(s.streams.length, (int idx) {
                  final st = s.streams[idx];
                  return _StreamDestinationCard(
                    stream: st,
                    presets: s.streamPlatformPresets,
                    revealKey: _revealKeys[idx],
                    onToggleReveal: () =>
                        setState(() => _revealKeys[idx] = !_revealKeys[idx]),
                    onUpdate:
                        ({
                          bool? enabled,
                          String? platform,
                          String? url,
                          String? key,
                        }) {
                          ctrl.updateStreamConfig(
                            idx,
                            enabled: enabled,
                            platform: platform,
                            serverUrl: url,
                            streamKey: key,
                          );
                        },
                  );
                }),
              ],
            ),
          ),

          const SizedBox(height: 12),
          // 3. SD / USB SSD Recording & ISO Recording Configuration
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
                  title: 'SD Card / USB SSD Recording & ISO Channels',
                  icon: Icons.sd_storage_rounded,
                  accent: BroadcastColors.pvwGreen,
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 20,
                  runSpacing: 12,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        const Text(
                          'Codec: ',
                          style: TextStyle(color: BroadcastColors.textMuted),
                        ),
                        SegmentedButton<int>(
                          segments: const <ButtonSegment<int>>[
                            ButtonSegment<int>(value: 0, label: Text('H.264')),
                            ButtonSegment<int>(value: 1, label: Text('H.265')),
                          ],
                          selected: <int>{s.recordFormat},
                          onSelectionChanged: (Set<int> v) =>
                              ctrl.setRecordSettings(format: v.first),
                        ),
                      ],
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        const Text(
                          'Quality: ',
                          style: TextStyle(color: BroadcastColors.textMuted),
                        ),
                        SegmentedButton<int>(
                          segments: const <ButtonSegment<int>>[
                            ButtonSegment<int>(value: 0, label: Text('High')),
                            ButtonSegment<int>(value: 1, label: Text('Good')),
                            ButtonSegment<int>(value: 2, label: Text('Med')),
                            ButtonSegment<int>(value: 3, label: Text('Low')),
                          ],
                          selected: <int>{s.recordQuality.clamp(0, 3)},
                          onSelectionChanged: (Set<int> v) =>
                              ctrl.setRecordSettings(quality: v.first),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  'Storage Status: ${s.recordFreeSpaceGb.toStringAsFixed(1)} GB tersedia (~${s.recordFreeTimeMin} menit rekaman tersisa)',
                  style: const TextStyle(
                    fontSize: 12,
                    color: BroadcastColors.pvwGreen,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  'ISO Recording Channels (GoStream ISO Firmware):',
                  style: TextStyle(
                    fontSize: 12,
                    color: BroadcastColors.textMuted,
                  ),
                ),
                const SizedBox(height: 6),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: s.isoRecordChannels.entries.map((
                    MapEntry<int, bool> e,
                  ) {
                    return FilterChip(
                      label: Text('ISO ${GoStreamSourceId.shortLabel(e.key)}'),
                      selected: e.value,
                      onSelected: (bool v) => ctrl.setRecordSettings(
                        isoChannelId: e.key,
                        isoEnabled: v,
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StreamDestinationCard extends StatefulWidget {
  final StreamChannelState stream;
  final List<StreamPlatformPreset> presets;
  final bool revealKey;
  final VoidCallback onToggleReveal;
  final void Function({
    bool? enabled,
    String? platform,
    String? url,
    String? key,
  })
  onUpdate;

  const _StreamDestinationCard({
    required this.stream,
    required this.presets,
    required this.revealKey,
    required this.onToggleReveal,
    required this.onUpdate,
  });

  @override
  State<_StreamDestinationCard> createState() => _StreamDestinationCardState();
}

class _StreamDestinationCardState extends State<_StreamDestinationCard> {
  late final TextEditingController _urlCtrl;
  late final TextEditingController _keyCtrl;

  @override
  void initState() {
    super.initState();
    _urlCtrl = TextEditingController(text: widget.stream.serverUrl);
    _keyCtrl = TextEditingController(text: widget.stream.streamKey);
  }

  @override
  void didUpdateWidget(covariant _StreamDestinationCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.stream.serverUrl != _urlCtrl.text &&
        !FocusScope.of(context).hasFocus) {
      _urlCtrl.text = widget.stream.serverUrl;
    }
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    _keyCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final st = widget.stream;
    final statusColor = st.status == 1
        ? BroadcastColors.pgmRed
        : (st.enabled ? BroadcastColors.pvwGreen : BroadcastColors.textMuted);
    final statusText = st.status == 1
        ? 'LIVE STREAMING'
        : (st.enabled ? 'ENABLED (STANDBY)' : 'DISABLED');

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: BroadcastColors.bgCard,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: st.status == 1
              ? BroadcastColors.pgmRed
              : BroadcastColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                'STREAM ${st.index + 1} • ${st.platform}',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: statusColor),
                ),
                child: Text(
                  statusText,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    color: statusColor,
                  ),
                ),
              ),
              const Spacer(),
              Switch.adaptive(
                value: st.enabled,
                onChanged: (bool v) => widget.onUpdate(enabled: v),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: widget.presets.map((StreamPlatformPreset p) {
              return ActionChip(
                visualDensity: VisualDensity.compact,
                label: Text(p.name, style: const TextStyle(fontSize: 11)),
                onPressed: () {
                  _urlCtrl.text = p.url;
                  widget.onUpdate(platform: p.name, url: p.url);
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              Expanded(
                flex: 3,
                child: TextField(
                  controller: _urlCtrl,
                  decoration: const InputDecoration(
                    labelText: 'RTMP / RTMPS Server URL',
                    isDense: true,
                  ),
                  onSubmitted: (String v) => widget.onUpdate(url: v.trim()),
                  onChanged: (String v) => widget.onUpdate(url: v.trim()),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                flex: 2,
                child: TextField(
                  controller: _keyCtrl,
                  obscureText: !widget.revealKey,
                  decoration: InputDecoration(
                    labelText: 'Stream Key',
                    isDense: true,
                    suffixIcon: IconButton(
                      icon: Icon(
                        widget.revealKey
                            ? Icons.visibility_off_rounded
                            : Icons.visibility_rounded,
                        size: 18,
                      ),
                      onPressed: widget.onToggleReveal,
                    ),
                  ),
                  onSubmitted: (String v) => widget.onUpdate(key: v.trim()),
                  onChanged: (String v) => widget.onUpdate(key: v.trim()),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
