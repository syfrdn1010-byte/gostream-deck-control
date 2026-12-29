import 'package:material_ui/material_ui.dart';

import 'controllers/gostream_controller.dart';
import 'protocol/gostream_constants.dart';
import 'protocol/gostream_transport.dart';
import 'ui/tabs/audio_mixer_tab.dart';
import 'ui/tabs/keyers_supersource_tab.dart';
import 'ui/tabs/macros_tab.dart';
import 'ui/tabs/ptz_control_tab.dart';
import 'ui/tabs/settings_tally_tab.dart';
import 'ui/tabs/stream_record_tab.dart';
import 'ui/tabs/switcher_tab.dart';
import 'ui/theme/broadcast_theme.dart';
import 'ui/widgets/connection_sheet.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const GoStreamControlApp());
}

class GoStreamControlApp extends StatefulWidget {
  final GoStreamController? controller;

  const GoStreamControlApp({super.key, this.controller});

  @override
  State<GoStreamControlApp> createState() => _GoStreamControlAppState();
}

class _GoStreamControlAppState extends State<GoStreamControlApp> {
  late final GoStreamController _controller;
  late final bool _ownsController;

  @override
  void initState() {
    super.initState();
    if (widget.controller != null) {
      _controller = widget.controller!;
      _ownsController = false;
    } else {
      _controller = GoStreamController();
      _ownsController = true;
    }
  }

  @override
  void dispose() {
    if (_ownsController) {
      _controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'OSEE GoStream Control',
      debugShowCheckedModeBanner: false,
      theme: buildBroadcastTheme(),
      home: GoStreamStudioShell(controller: _controller),
    );
  }
}

class GoStreamStudioShell extends StatefulWidget {
  final GoStreamController controller;

  const GoStreamStudioShell({super.key, required this.controller});

  @override
  State<GoStreamStudioShell> createState() => _GoStreamStudioShellState();
}

class _GoStreamStudioShellState extends State<GoStreamStudioShell> {
  int _tabIndex = 0;

  void _openConnectionSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext context) =>
          ConnectionManagerSheet(controller: widget.controller),
    );
  }

  void _openFullscreenTally() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (BuildContext context) =>
            FullscreenTallyPage(controller: widget.controller),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (BuildContext context, _) {
        final ctrl = widget.controller;
        final s = ctrl.state;
        final isTabletLandscape = MediaQuery.sizeOf(context).width >= 860;

        final pages = <Widget>[
          SwitcherTab(controller: ctrl),
          PtzControlTab(controller: ctrl),
          KeyersSuperSourceTab(controller: ctrl),
          AudioMixerTab(controller: ctrl),
          StreamRecordTab(controller: ctrl),
          MacrosTab(controller: ctrl),
          SettingsTallyTab(
            controller: ctrl,
            onOpenFullscreenTally: _openFullscreenTally,
          ),
        ];

        return Scaffold(
          appBar: PreferredSize(
            preferredSize: const Size.fromHeight(54),
            child: _BroadcastTopBar(
              controller: ctrl,
              onTapConnection: _openConnectionSheet,
              onTapTally: _openFullscreenTally,
            ),
          ),
          body: Column(
            children: <Widget>[
              // Disconnected quick prompt bar so user can connect LAN or test Simulator in 1 tap
              if (!ctrl.isConnected)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 7,
                  ),
                  color: const Color(0xFF1C2333),
                  child: Wrap(
                    spacing: 10,
                    runSpacing: 6,
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: <Widget>[
                      const Text(
                        'Belum terhubung ke OSEE GoStream Deck di jaringan Wi-Fi/LAN.',
                        style: TextStyle(
                          fontSize: 12,
                          color: BroadcastColors.textPrimary,
                        ),
                      ),
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        children: <Widget>[
                          FilledButton.tonalIcon(
                            style: FilledButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                            ),
                            onPressed: () => ctrl.startSimulator(
                              simulatedModel: GoStreamModelType.deck,
                            ),
                            icon: const Icon(Icons.memory_rounded, size: 15),
                            label: const Text('Coba Simulator'),
                          ),
                          FilledButton.icon(
                            style: FilledButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              backgroundColor: BroadcastColors.pvwGreen,
                              foregroundColor: Colors.black,
                            ),
                            onPressed: _openConnectionSheet,
                            icon: const Icon(Icons.wifi_find_rounded, size: 15),
                            label: const Text(
                              'Scan / Connect IP',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              if (s.activeRecordingMacroIndex != null)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 5,
                  ),
                  color: BroadcastColors.pgmRedDark,
                  child: Row(
                    children: <Widget>[
                      const Icon(
                        Icons.fiber_manual_record_rounded,
                        size: 15,
                        color: BroadcastColors.pgmRed,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'MACRO #${s.activeRecordingMacroIndex! + 1} SEDANG DIREKAM — setiap perintah switcher disimpan ke slot macro.',
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      TextButton(
                        onPressed: ctrl.stopMacroRecord,
                        child: const Text('STOP RECORD'),
                      ),
                    ],
                  ),
                ),
              Expanded(
                child: isTabletLandscape
                    ? Row(
                        children: <Widget>[
                          NavigationRail(
                            backgroundColor: BroadcastColors.bgPanel,
                            selectedIndex: _tabIndex,
                            labelType: NavigationRailLabelType.all,
                            selectedIconTheme: const IconThemeData(
                              color: BroadcastColors.accentCyan,
                            ),
                            onDestinationSelected: (int idx) =>
                                setState(() => _tabIndex = idx),
                            destinations: const <NavigationRailDestination>[
                              NavigationRailDestination(
                                icon: Icon(Icons.switch_video_outlined),
                                selectedIcon: Icon(Icons.switch_video_rounded),
                                label: Text('Switcher'),
                              ),
                              NavigationRailDestination(
                                icon: Icon(Icons.videocam_outlined),
                                selectedIcon: Icon(Icons.videocam_rounded),
                                label: Text('PTZ'),
                              ),
                              NavigationRailDestination(
                                icon: Icon(Icons.layers_outlined),
                                selectedIcon: Icon(Icons.layers_rounded),
                                label: Text('Key & S/SRC'),
                              ),
                              NavigationRailDestination(
                                icon: Icon(Icons.equalizer_rounded),
                                selectedIcon: Icon(Icons.graphic_eq_rounded),
                                label: Text('Audio'),
                              ),
                              NavigationRailDestination(
                                icon: Icon(Icons.sensors_rounded),
                                selectedIcon: Icon(
                                  Icons.wifi_tethering_rounded,
                                ),
                                label: Text('Live/Rec'),
                              ),
                              NavigationRailDestination(
                                icon: Icon(Icons.bolt_outlined),
                                selectedIcon: Icon(Icons.bolt_rounded),
                                label: Text('Macros'),
                              ),
                              NavigationRailDestination(
                                icon: Icon(Icons.tune_rounded),
                                selectedIcon: Icon(Icons.settings_rounded),
                                label: Text('Settings'),
                              ),
                            ],
                          ),
                          const VerticalDivider(width: 1),
                          Expanded(child: pages[_tabIndex]),
                        ],
                      )
                    : pages[_tabIndex],
              ),
            ],
          ),
          bottomNavigationBar: isTabletLandscape
              ? null
              : _BroadcastBottomBar(
                  selectedIndex: _tabIndex,
                  onSelect: (int idx) => setState(() => _tabIndex = idx),
                ),
        );
      },
    );
  }
}

class _BroadcastBottomBar extends StatelessWidget {
  final int selectedIndex;
  final ValueChanged<int> onSelect;

  const _BroadcastBottomBar({
    required this.selectedIndex,
    required this.onSelect,
  });

  static const List<({IconData icon, IconData activeIcon, String label})>
  _items = <({IconData icon, IconData activeIcon, String label})>[
    (
      icon: Icons.switch_video_outlined,
      activeIcon: Icons.switch_video_rounded,
      label: 'Switcher',
    ),
    (
      icon: Icons.videocam_outlined,
      activeIcon: Icons.videocam_rounded,
      label: 'PTZ',
    ),
    (
      icon: Icons.layers_outlined,
      activeIcon: Icons.layers_rounded,
      label: 'Key/SSRC',
    ),
    (
      icon: Icons.equalizer_rounded,
      activeIcon: Icons.graphic_eq_rounded,
      label: 'Audio',
    ),
    (
      icon: Icons.wifi_tethering_rounded,
      activeIcon: Icons.sensors_rounded,
      label: 'Live/Rec',
    ),
    (
      icon: Icons.bolt_outlined,
      activeIcon: Icons.bolt_rounded,
      label: 'Macros',
    ),
    (
      icon: Icons.settings_outlined,
      activeIcon: Icons.settings_rounded,
      label: 'System',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: BroadcastColors.bgPanel,
        border: Border(top: BorderSide(color: BroadcastColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 60,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Row(
              children: List<Widget>.generate(_items.length, (int i) {
                final item = _items[i];
                final active = i == selectedIndex;
                return InkWell(
                  onTap: () => onSelect(i),
                  borderRadius: BorderRadius.circular(10),
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 66),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 6,
                    ),
                    margin: const EdgeInsets.symmetric(
                      horizontal: 2,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: active
                          ? BroadcastColors.accentCyan.withValues(alpha: 0.18)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Icon(
                          active ? item.activeIcon : item.icon,
                          size: 20,
                          color: active
                              ? BroadcastColors.accentCyan
                              : BroadcastColors.textMuted,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          item.label,
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: active
                                ? FontWeight.w800
                                : FontWeight.w600,
                            color: active
                                ? BroadcastColors.accentCyan
                                : BroadcastColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            ),
          ),
        ),
      ),
    );
  }
}

class _BroadcastTopBar extends StatelessWidget {
  final GoStreamController controller;
  final VoidCallback onTapConnection;
  final VoidCallback onTapTally;

  const _BroadcastTopBar({
    required this.controller,
    required this.onTapConnection,
    required this.onTapTally,
  });

  @override
  Widget build(BuildContext context) {
    final s = controller.state;
    final Color connColor = switch (controller.phase) {
      GoStreamConnectionPhase.connected => BroadcastColors.pvwGreen,
      GoStreamConnectionPhase.simulator => BroadcastColors.keyAmber,
      GoStreamConnectionPhase.connecting ||
      GoStreamConnectionPhase.syncing => BroadcastColors.accentCyan,
      GoStreamConnectionPhase.error => BroadcastColors.pgmRed,
      GoStreamConnectionPhase.disconnected => BroadcastColors.textMuted,
    };

    final String connLabel = switch (controller.phase) {
      GoStreamConnectionPhase.connected => controller.connectedAddress,
      GoStreamConnectionPhase.simulator => 'SIMULATOR',
      GoStreamConnectionPhase.connecting => 'CONNECTING...',
      GoStreamConnectionPhase.syncing => 'SYNCING...',
      GoStreamConnectionPhase.error => 'ERROR',
      GoStreamConnectionPhase.disconnected => 'OFFLINE',
    };

    return Container(
      decoration: const BoxDecoration(
        color: BroadcastColors.bgPanel,
        border: Border(bottom: BorderSide(color: BroadcastColors.border)),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: <Widget>[
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Image.asset(
                  'assets/images/app_logo.png',
                  width: 34,
                  height: 34,
                  fit: BoxFit.cover,
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      s.deviceName.toUpperCase().startsWith('OSEE')
                          ? s.deviceName
                          : 'OSEE ${s.deviceName}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.5,
                      ),
                    ),
                    Text(
                      'PGM: ${GoStreamSourceId.shortLabel(s.pgmSrc, s.customSourceNames)} • PVW: ${GoStreamSourceId.shortLabel(s.pvwSrc, s.customSourceNames)} • ${s.outFormat}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 10.5,
                        color: BroadcastColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              if (s.liveMasterStatus == 1)
                _statusPill('LIVE', BroadcastColors.pgmRed),
              if (s.recordingStatus > 0)
                _statusPill(
                  s.recordingStatus == 2 ? 'ISO REC' : 'REC',
                  BroadcastColors.pgmRed,
                ),
              if (s.ftbActive) _statusPill('FTB', BroadcastColors.pgmRed),
              IconButton(
                tooltip: 'Fullscreen Camera Tally',
                onPressed: onTapTally,
                icon: const Icon(Icons.lightbulb_outline_rounded, size: 20),
              ),
              InkWell(
                onTap: onTapConnection,
                borderRadius: BorderRadius.circular(20),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: BroadcastColors.bgDeep,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: connColor.withValues(alpha: 0.8)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: <Widget>[
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: connColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        connLabel,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: connColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _statusPill(String text, Color color) {
    return Container(
      margin: const EdgeInsets.only(right: 6),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w900,
          color: Colors.white,
        ),
      ),
    );
  }
}
