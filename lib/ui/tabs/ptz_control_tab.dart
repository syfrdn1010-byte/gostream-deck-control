import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../controllers/gostream_controller.dart';
import '../../controllers/ptz_controller.dart';
import '../../models/ptz_models.dart';
import '../../protocol/gostream_constants.dart';
import '../../protocol/ptz_visca_codec.dart';
import '../theme/broadcast_theme.dart';

/// Full LAN IP PTZ Camera Control tab integrated with the OSEE GoStream Deck
/// switcher buses (Follow PVW / Follow PGM, quick CUT/AUTO bar, 2D virtual
/// joystick, 8-way D-Pad, Zoom/Focus rockers, 12 Presets, Exposure/WB/OSD,
/// and ONVIF + VISCA LAN camera scanner).
class PtzControlTab extends StatelessWidget {
  final GoStreamController controller;

  const PtzControlTab({super.key, required this.controller});

  @override
  Widget build(BuildContext context) {
    final ptz = controller.ptz;
    return ListenableBuilder(
      listenable: Listenable.merge(<Listenable>[controller, ptz]),
      builder: (BuildContext context, _) {
        final cam = ptz.activeCamera;
        final rt = ptz.activeRuntime;
        final s = controller.state;

        return LayoutBuilder(
          builder: (BuildContext context, BoxConstraints constraints) {
            final isWide = constraints.maxWidth >= 820;
            return ListView(
              padding: const EdgeInsets.all(12),
              children: <Widget>[
                _buildCameraSelectorPanel(
                  context,
                  ptz,
                  cam,
                  s.pgmSrc,
                  s.pvwSrc,
                ),
                const SizedBox(height: 12),
                if (isWide)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Expanded(
                        flex: 11,
                        child: _buildMotionLensPanel(context, ptz, cam, rt),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        flex: 10,
                        child: Column(
                          children: <Widget>[
                            _buildPresetsPanel(context, ptz, cam, rt),
                            const SizedBox(height: 12),
                            _buildImageSystemPanel(context, ptz, rt),
                          ],
                        ),
                      ),
                    ],
                  )
                else ...<Widget>[
                  _buildMotionLensPanel(context, ptz, cam, rt),
                  const SizedBox(height: 12),
                  _buildPresetsPanel(context, ptz, cam, rt),
                  const SizedBox(height: 12),
                  _buildImageSystemPanel(context, ptz, rt),
                ],
                const SizedBox(height: 12),
                _buildTelemetryPanel(cam, rt, ptz.isSimulated),
                const SizedBox(height: 24),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildCameraSelectorPanel(
    BuildContext context,
    PtzController ptz,
    PtzCameraProfile activeCam,
    int pgmSrc,
    int pvwSrc,
  ) {
    final s = controller.state;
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
            title: 'PTZ Camera Control (VISCA IP • ONVIF • HTTP CGI)',
            icon: Icons.videocam_rounded,
            accent: BroadcastColors.accentCyan,
            trailing: Wrap(
              spacing: 8,
              runSpacing: 6,
              children: <Widget>[
                FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: () => _openDiscoverySheet(context, ptz),
                  icon: const Icon(Icons.radar_rounded, size: 16),
                  label: const Text('Scan PTZ'),
                ),
                FilledButton.tonalIcon(
                  style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                  onPressed: () =>
                      _openCameraConfigSheet(context, ptz, activeCam),
                  icon: const Icon(Icons.settings_ethernet_rounded, size: 16),
                  label: const Text('Setup Cam'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          // 7 Camera Slot Chips with live PGM/PVW Tally dots
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: ptz.cameras.map((PtzCameraProfile cam) {
                final selected = cam.slot == ptz.selectedSlot;
                final isPgm =
                    cam.linkedSourceId != null && cam.linkedSourceId == pgmSrc;
                final isPvw =
                    cam.linkedSourceId != null && cam.linkedSourceId == pvwSrc;
                final tallyColor = isPgm
                    ? BroadcastColors.pgmRed
                    : (isPvw
                          ? BroadcastColors.pvwGreen
                          : BroadcastColors.border);
                final linkLabel = cam.linkedSourceId != null
                    ? GoStreamSourceId.shortLabel(
                        cam.linkedSourceId!,
                        s.customSourceNames,
                      )
                    : 'UNLINKED';

                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => ptz.selectCamera(cam.slot),
                    onLongPress: () =>
                        _openCameraConfigSheet(context, ptz, cam),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 120),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: selected
                            ? BroadcastColors.accentCyan.withValues(alpha: 0.16)
                            : BroadcastColors.bgCard,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: selected
                              ? BroadcastColors.accentCyan
                              : (isPgm || isPvw
                                    ? tallyColor
                                    : BroadcastColors.border),
                          width: selected ? 1.8 : 1.0,
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(
                              color: isPgm || isPvw
                                  ? tallyColor
                                  : BroadcastColors.textMuted,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 7),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Text(
                                cam.name,
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: selected
                                      ? BroadcastColors.accentCyan
                                      : BroadcastColors.textPrimary,
                                ),
                              ),
                              Text(
                                '$linkLabel • ${cam.host}',
                                style: const TextStyle(
                                  fontSize: 10,
                                  color: BroadcastColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 10),
          // Switcher Follow Mode + Quick Solo Operator Bus Control
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              const Text(
                'Bus Sync:',
                style: TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  color: BroadcastColors.textMuted,
                ),
              ),
              for (final mode in PtzFollowMode.values)
                ChoiceChip(
                  visualDensity: VisualDensity.compact,
                  label: Text(mode.label, style: const TextStyle(fontSize: 11)),
                  selected: ptz.followMode == mode,
                  onSelected: (_) =>
                      ptz.setFollowMode(mode, pgmSrc: pgmSrc, pvwSrc: pvwSrc),
                ),
              if (activeCam.linkedSourceId != null)
                FilledButton.tonal(
                  style: FilledButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    backgroundColor: BroadcastColors.pvwGreen.withValues(
                      alpha: 0.18,
                    ),
                    foregroundColor: BroadcastColors.pvwGreen,
                  ),
                  onPressed: () =>
                      controller.selectPvw(activeCam.linkedSourceId!),
                  child: Text(
                    'PVW ← ${GoStreamSourceId.shortLabel(activeCam.linkedSourceId!, s.customSourceNames)}',
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              FilledButton(
                style: FilledButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  backgroundColor: BroadcastColors.pgmRed,
                  foregroundColor: Colors.white,
                ),
                onPressed: controller.performCut,
                child: const Text(
                  'CUT',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900),
                ),
              ),
              FilledButton(
                style: FilledButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  backgroundColor: BroadcastColors.keyAmber,
                  foregroundColor: Colors.black,
                ),
                onPressed: controller.performAuto,
                child: const Text(
                  'AUTO',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w900),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMotionLensPanel(
    BuildContext context,
    PtzController ptz,
    PtzCameraProfile cam,
    PtzCameraRuntimeState rt,
  ) {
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
            title: 'Pan / Tilt Joystick • Zoom & Focus',
            icon: Icons.control_camera_rounded,
            accent: BroadcastColors.accentCyan,
            trailing: Text(
              '${cam.protocol.label} • Addr ${cam.cameraAddress}',
              style: const TextStyle(
                fontSize: 10.5,
                color: BroadcastColors.textMuted,
              ),
            ),
          ),
          const SizedBox(height: 12),
          LayoutBuilder(
            builder: (BuildContext context, BoxConstraints c) {
              final stackControls = c.maxWidth < 460;
              final joystick = _VirtualPtzJoystick(
                panPos: rt.panPosition,
                tiltPos: rt.tiltPosition,
                onVector: ptz.driveJoystick,
                onRelease: ptz.stopPanTilt,
              );
              final dpadAndLens = Column(
                children: <Widget>[
                  _buildDpadGrid(ptz),
                  const SizedBox(height: 12),
                  _buildZoomAndFocusRockers(ptz, rt),
                ],
              );

              if (stackControls) {
                return Column(
                  children: <Widget>[
                    Center(child: joystick),
                    const SizedBox(height: 14),
                    dpadAndLens,
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  joystick,
                  const SizedBox(width: 14),
                  Expanded(child: dpadAndLens),
                ],
              );
            },
          ),
          const Divider(height: 22),
          LabeledSliderRow(
            label: 'Pan Speed',
            valueText: '${ptz.panSpeed} / 24',
            value: ptz.panSpeed.toDouble(),
            min: 1,
            max: 24,
            divisions: 23,
            onChanged: (double v) => ptz.setPanSpeed(v.round()),
          ),
          LabeledSliderRow(
            label: 'Tilt Speed',
            valueText: '${ptz.tiltSpeed} / 20',
            value: ptz.tiltSpeed.toDouble(),
            min: 1,
            max: 20,
            divisions: 19,
            onChanged: (double v) => ptz.setTiltSpeed(v.round()),
          ),
          LabeledSliderRow(
            label: 'Zoom Speed',
            valueText: '${ptz.zoomSpeed} / 7',
            value: ptz.zoomSpeed.toDouble(),
            min: 0,
            max: 7,
            divisions: 7,
            onChanged: (double v) => ptz.setZoomSpeed(v.round()),
          ),
        ],
      ),
    );
  }

  Widget _buildDpadGrid(PtzController ptz) {
    Widget dirBtn(
      IconData icon,
      PtzPanDirection pan,
      PtzTiltDirection tilt, {
      String? tooltip,
    }) {
      return _HoldActionButton(
        icon: icon,
        tooltip: tooltip,
        onHoldStart: () => ptz.movePanTilt(pan: pan, tilt: tilt),
        onHoldEnd: ptz.stopPanTilt,
      );
    }

    return Column(
      children: <Widget>[
        Row(
          children: <Widget>[
            Expanded(
              child: dirBtn(
                Icons.north_west_rounded,
                PtzPanDirection.left,
                PtzTiltDirection.up,
                tooltip: 'Up-Left',
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: dirBtn(
                Icons.keyboard_arrow_up_rounded,
                PtzPanDirection.stop,
                PtzTiltDirection.up,
                tooltip: 'Tilt Up',
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: dirBtn(
                Icons.north_east_rounded,
                PtzPanDirection.right,
                PtzTiltDirection.up,
                tooltip: 'Up-Right',
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: <Widget>[
            Expanded(
              child: dirBtn(
                Icons.keyboard_arrow_left_rounded,
                PtzPanDirection.left,
                PtzTiltDirection.stop,
                tooltip: 'Pan Left',
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: BroadcastPushButton(
                label: 'HOME',
                icon: Icons.home_rounded,
                height: 46,
                active: false,
                activeColor: BroadcastColors.accentCyan,
                onTap: ptz.goHome,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: dirBtn(
                Icons.keyboard_arrow_right_rounded,
                PtzPanDirection.right,
                PtzTiltDirection.stop,
                tooltip: 'Pan Right',
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: <Widget>[
            Expanded(
              child: dirBtn(
                Icons.south_west_rounded,
                PtzPanDirection.left,
                PtzTiltDirection.down,
                tooltip: 'Down-Left',
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: dirBtn(
                Icons.keyboard_arrow_down_rounded,
                PtzPanDirection.stop,
                PtzTiltDirection.down,
                tooltip: 'Tilt Down',
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: dirBtn(
                Icons.south_east_rounded,
                PtzPanDirection.right,
                PtzTiltDirection.down,
                tooltip: 'Down-Right',
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildZoomAndFocusRockers(
    PtzController ptz,
    PtzCameraRuntimeState rt,
  ) {
    final zoomMagnification = (1.0 + rt.zoomPosition * 19.0).toStringAsFixed(1);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Row(
          children: <Widget>[
            const Text(
              'ZOOM',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: BroadcastColors.textMuted,
              ),
            ),
            const Spacer(),
            Text(
              '${zoomMagnification}x',
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w800,
                color: BroadcastColors.pvwGreen,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: LinearProgressIndicator(
            value: rt.zoomPosition,
            minHeight: 6,
            backgroundColor: BroadcastColors.bgDeep,
            color: BroadcastColors.pvwGreen,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: <Widget>[
            Expanded(
              child: _HoldActionButton(
                label: 'WIDE −',
                icon: Icons.zoom_out_rounded,
                accent: BroadcastColors.pvwGreen,
                onHoldStart: ptz.zoomWide,
                onHoldEnd: ptz.zoomStop,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _HoldActionButton(
                label: 'TELE +',
                icon: Icons.zoom_in_rounded,
                accent: BroadcastColors.pvwGreen,
                onHoldStart: ptz.zoomTele,
                onHoldEnd: ptz.zoomStop,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          children: <Widget>[
            Expanded(
              child: BroadcastPushButton(
                label: rt.autoFocus ? 'AF AUTO' : 'MF MANUAL',
                height: 40,
                active: rt.autoFocus,
                activeColor: BroadcastColors.accentCyan,
                onTap: () => ptz.setFocusAuto(!rt.autoFocus),
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: BroadcastPushButton(
                label: '1-PUSH AF',
                height: 40,
                active: false,
                activeColor: BroadcastColors.keyAmber,
                onTap: ptz.triggerOnePushFocus,
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: <Widget>[
            Expanded(
              child: _HoldActionButton(
                label: 'FOCUS NEAR',
                height: 40,
                onHoldStart: ptz.focusNear,
                onHoldEnd: ptz.focusStop,
              ),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: _HoldActionButton(
                label: 'FOCUS FAR',
                height: 40,
                onHoldStart: ptz.focusFar,
                onHoldEnd: ptz.focusStop,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildPresetsPanel(
    BuildContext context,
    PtzController ptz,
    PtzCameraProfile cam,
    PtzCameraRuntimeState rt,
  ) {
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
            title: 'Camera Presets (1–12)',
            icon: Icons.bookmarks_rounded,
            accent: ptz.presetSaveMode
                ? BroadcastColors.pgmRed
                : BroadcastColors.keyAmber,
            trailing: FilterChip(
              visualDensity: VisualDensity.compact,
              selectedColor: BroadcastColors.pgmRed.withValues(alpha: 0.25),
              checkmarkColor: BroadcastColors.pgmRed,
              label: Text(
                ptz.presetSaveMode ? 'SAVING: Tap Slot' : 'Save Mode',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: ptz.presetSaveMode
                      ? BroadcastColors.pgmRed
                      : BroadcastColors.textPrimary,
                ),
              ),
              selected: ptz.presetSaveMode,
              onSelected: ptz.setPresetSaveMode,
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Ketuk untuk Recall preset, aktifkan Save Mode untuk menyimpan posisi, atau tekan lama untuk ubah nama/hapus.',
            style: TextStyle(fontSize: 11, color: BroadcastColors.textMuted),
          ),
          const SizedBox(height: 10),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 1.45,
            ),
            itemCount: 12,
            itemBuilder: (BuildContext context, int index) {
              final presetNum = index + 1;
              final isSaved = cam.savedPresets.contains(presetNum);
              final isActive = rt.activePreset == presetNum;
              final label = cam.presetNames[presetNum];

              final Color borderCol = ptz.presetSaveMode
                  ? BroadcastColors.pgmRed
                  : (isActive
                        ? BroadcastColors.pvwGreen
                        : (isSaved
                              ? BroadcastColors.accentCyan.withValues(
                                  alpha: 0.65,
                                )
                              : BroadcastColors.border));

              final Color bgCol = isActive
                  ? BroadcastColors.pvwGreen.withValues(alpha: 0.2)
                  : (ptz.presetSaveMode
                        ? BroadcastColors.pgmRed.withValues(alpha: 0.12)
                        : BroadcastColors.bgCard);

              return InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => ptz.triggerPreset(presetNum),
                onLongPress: () =>
                    _openPresetOptionsDialog(context, ptz, presetNum, label),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 4,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: bgCol,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: borderCol,
                      width: isActive ? 1.8 : 1.0,
                    ),
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: <Widget>[
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: <Widget>[
                            if (isSaved)
                              Container(
                                width: 6,
                                height: 6,
                                margin: const EdgeInsets.only(right: 4),
                                decoration: BoxDecoration(
                                  color: isActive
                                      ? BroadcastColors.pvwGreen
                                      : BroadcastColors.accentCyan,
                                  shape: BoxShape.circle,
                                ),
                              ),
                            Text(
                              'P$presetNum',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w900,
                                color: isActive
                                    ? BroadcastColors.pvwGreen
                                    : BroadcastColors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                        if (label != null && label.isNotEmpty)
                          Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 9.5,
                              color: BroadcastColors.textMuted,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildImageSystemPanel(
    BuildContext context,
    PtzController ptz,
    PtzCameraRuntimeState rt,
  ) {
    const wbModes = <String>[
      'Auto',
      'Indoor',
      'Outdoor',
      'OnePush',
      'ATW',
      'Manual',
    ];
    const expModes = <String>['Auto', 'Manual', 'Shutter', 'Iris', 'Bright'];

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
            title: 'Exposure • White Balance • Camera Menu',
            icon: Icons.camera_outlined,
            accent: BroadcastColors.keyAmber,
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: wbModes.contains(rt.whiteBalance)
                      ? rt.whiteBalance
                      : 'Auto',
                  isExpanded: true,
                  decoration: const InputDecoration(
                    labelText: 'White Balance',
                    isDense: true,
                  ),
                  items: wbModes
                      .map(
                        (String m) =>
                            DropdownMenuItem<String>(value: m, child: Text(m)),
                      )
                      .toList(),
                  onChanged: (String? v) {
                    if (v != null) ptz.setWhiteBalance(v);
                  },
                ),
              ),
              const SizedBox(width: 8),
              FilledButton.tonal(
                onPressed: ptz.triggerOnePushWhiteBalance,
                child: const Text('Push WB'),
              ),
            ],
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: expModes.contains(rt.exposureMode)
                ? rt.exposureMode
                : 'Auto',
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Exposure Mode',
              isDense: true,
            ),
            items: expModes
                .map(
                  (String m) =>
                      DropdownMenuItem<String>(value: m, child: Text(m)),
                )
                .toList(),
            onChanged: (String? v) {
              if (v != null) ptz.setExposureMode(v);
            },
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              FilterChip(
                label: const Text('Backlight Comp'),
                selected: rt.backlightComp,
                onSelected: ptz.setBacklight,
              ),
              FilterChip(
                label: Text(rt.powerOn ? 'Power: ON' : 'Power: STANDBY'),
                selected: rt.powerOn,
                onSelected: ptz.setPower,
              ),
              ActionChip(
                avatar: const Icon(Icons.menu_open_rounded, size: 16),
                label: const Text('Camera OSD Menu'),
                onPressed: ptz.toggleOsdMenu,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildTelemetryPanel(
    PtzCameraProfile cam,
    PtzCameraRuntimeState rt,
    bool isSimulated,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: BroadcastColors.bgCard,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: rt.lastError != null
              ? BroadcastColors.pgmRed.withValues(alpha: 0.7)
              : BroadcastColors.border,
        ),
      ),
      child: Row(
        children: <Widget>[
          Icon(
            rt.lastError != null
                ? Icons.warning_amber_rounded
                : Icons.terminal_rounded,
            size: 16,
            color: rt.lastError != null
                ? BroadcastColors.pgmRed
                : BroadcastColors.accentCyan,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  '${cam.name} • ${cam.host}:${cam.port} (${cam.protocol.label})${isSimulated ? ' • SIMULATOR' : ''}',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: BroadcastColors.textPrimary,
                  ),
                ),
                Text(
                  rt.lastError != null
                      ? 'Error: ${rt.lastError}'
                      : 'Last TX: ${rt.lastCommandSummary}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontFamily: 'monospace',
                    color: rt.lastError != null
                        ? BroadcastColors.pgmRed
                        : BroadcastColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _openPresetOptionsDialog(
    BuildContext context,
    PtzController ptz,
    int presetNum,
    String? existingLabel,
  ) async {
    final labelCtrl = TextEditingController(text: existingLabel ?? '');
    await showDialog<void>(
      context: context,
      builder: (BuildContext ctx) {
        return AlertDialog(
          backgroundColor: BroadcastColors.bgPanel,
          title: Text('Preset P$presetNum — ${ptz.activeCamera.name}'),
          content: TextField(
            controller: labelCtrl,
            decoration: const InputDecoration(
              labelText: 'Nama Preset (misal: Wide, Mimbar, Host)',
              isDense: true,
            ),
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () {
                ptz.clearPreset(presetNum);
                Navigator.of(ctx).pop();
              },
              child: const Text(
                'Hapus Slot',
                style: TextStyle(color: BroadcastColors.pgmRed),
              ),
            ),
            FilledButton.tonal(
              onPressed: () {
                ptz.renamePreset(presetNum, labelCtrl.text);
                ptz.savePreset(presetNum);
                Navigator.of(ctx).pop();
              },
              child: const Text('Simpan Posisi & Nama'),
            ),
            FilledButton(
              onPressed: () {
                ptz.renamePreset(presetNum, labelCtrl.text);
                Navigator.of(ctx).pop();
              },
              child: const Text('Simpan Nama'),
            ),
          ],
        );
      },
    );
    labelCtrl.dispose();
  }

  void _openCameraConfigSheet(
    BuildContext context,
    PtzController ptz,
    PtzCameraProfile initial,
  ) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext ctx) => _PtzCameraConfigSheet(
        controller: controller,
        ptz: ptz,
        profile: initial,
      ),
    );
  }

  void _openDiscoverySheet(BuildContext context, PtzController ptz) {
    ptz.discoverCameras(subnetHint: controller.connectedAddress);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext ctx) =>
          _PtzDiscoverySheet(ptz: ptz, subnetHint: controller.connectedAddress),
    );
  }
}

/// Interactive 2D proportional virtual joystick with live camera reticle.
class _VirtualPtzJoystick extends StatefulWidget {
  final double panPos;
  final double tiltPos;
  final Future<void> Function(double dx, double dy) onVector;
  final Future<void> Function() onRelease;

  const _VirtualPtzJoystick({
    required this.panPos,
    required this.tiltPos,
    required this.onVector,
    required this.onRelease,
  });

  @override
  State<_VirtualPtzJoystick> createState() => _VirtualPtzJoystickState();
}

class _VirtualPtzJoystickState extends State<_VirtualPtzJoystick> {
  static const double _size = 200;
  static const double _radius = _size / 2;
  static const double _knobRadius = 26;
  Offset _knobOffset = Offset.zero;
  bool _dragging = false;

  void _handleDrag(Offset localPos) {
    final center = const Offset(_radius, _radius);
    Offset delta = localPos - center;
    final maxTravel = _radius - _knobRadius - 6;
    if (delta.distance > maxTravel) {
      delta = Offset.fromDirection(delta.direction, maxTravel);
    }
    setState(() {
      _dragging = true;
      _knobOffset = delta;
    });
    final nx = (delta.dx / maxTravel).clamp(-1.0, 1.0);
    final ny = (-delta.dy / maxTravel).clamp(-1.0, 1.0); // up is +1
    widget.onVector(nx, ny);
  }

  void _handleRelease() {
    setState(() {
      _dragging = false;
      _knobOffset = Offset.zero;
    });
    widget.onRelease();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onPanStart: (DragStartDetails d) => _handleDrag(d.localPosition),
      onPanUpdate: (DragUpdateDetails d) => _handleDrag(d.localPosition),
      onPanEnd: (_) => _handleRelease(),
      onPanCancel: _handleRelease,
      child: SizedBox(
        width: _size,
        height: _size,
        child: CustomPaint(
          painter: _JoystickPainter(
            knobOffset: _knobOffset,
            dragging: _dragging,
            panPos: widget.panPos,
            tiltPos: widget.tiltPos,
          ),
        ),
      ),
    );
  }
}

class _JoystickPainter extends CustomPainter {
  final Offset knobOffset;
  final bool dragging;
  final double panPos;
  final double tiltPos;

  _JoystickPainter({
    required this.knobOffset,
    required this.dragging,
    required this.panPos,
    required this.tiltPos,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 4;

    // Outer metallic well
    final bgPaint = Paint()
      ..shader = RadialGradient(
        colors: <Color>[BroadcastColors.bgCard, BroadcastColors.bgDeep],
      ).createShader(Rect.fromCircle(center: center, radius: radius));
    canvas.drawCircle(center, radius, bgPaint);

    // Rings & crosshairs
    final gridPaint = Paint()
      ..color = BroadcastColors.border
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    canvas.drawCircle(center, radius, gridPaint);
    canvas.drawCircle(center, radius * 0.62, gridPaint);
    canvas.drawCircle(center, radius * 0.28, gridPaint);
    canvas.drawLine(
      Offset(center.dx - radius, center.dy),
      Offset(center.dx + radius, center.dy),
      gridPaint,
    );
    canvas.drawLine(
      Offset(center.dx, center.dy - radius),
      Offset(center.dx, center.dy + radius),
      gridPaint,
    );

    // Live camera position reticle dot
    final reticlePos = Offset(
      center.dx + panPos.clamp(-1.0, 1.0) * (radius * 0.72),
      center.dy - tiltPos.clamp(-1.0, 1.0) * (radius * 0.72),
    );
    canvas.drawCircle(
      reticlePos,
      5,
      Paint()..color = BroadcastColors.pvwGreen.withValues(alpha: 0.8),
    );

    // Active vector line
    final knobCenter = center + knobOffset;
    if (dragging) {
      canvas.drawLine(
        center,
        knobCenter,
        Paint()
          ..color = BroadcastColors.accentCyan.withValues(alpha: 0.75)
          ..strokeWidth = 3,
      );
    }

    // Joystick thumb knob
    final knobFill = Paint()
      ..color = dragging
          ? BroadcastColors.accentCyan
          : BroadcastColors.bgElevated;
    final knobBorder = Paint()
      ..color = dragging
          ? Colors.white
          : BroadcastColors.accentCyan.withValues(alpha: 0.8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2;
    canvas.drawCircle(knobCenter, 24, knobFill);
    canvas.drawCircle(knobCenter, 24, knobBorder);
    canvas.drawCircle(
      knobCenter,
      6,
      Paint()..color = dragging ? Colors.black : BroadcastColors.accentCyan,
    );
  }

  @override
  bool shouldRepaint(covariant _JoystickPainter old) =>
      old.knobOffset != knobOffset ||
      old.dragging != dragging ||
      old.panPos != panPos ||
      old.tiltPos != tiltPos;
}

class _HoldActionButton extends StatefulWidget {
  final String? label;
  final IconData? icon;
  final double height;
  final Color accent;
  final String? tooltip;
  final Future<void> Function() onHoldStart;
  final Future<void> Function() onHoldEnd;

  const _HoldActionButton({
    this.label,
    this.icon,
    this.height = 46,
    this.accent = BroadcastColors.accentCyan,
    this.tooltip,
    required this.onHoldStart,
    required this.onHoldEnd,
  });

  @override
  State<_HoldActionButton> createState() => _HoldActionButtonState();
}

class _HoldActionButtonState extends State<_HoldActionButton> {
  bool _pressed = false;

  void _start() {
    if (_pressed) return;
    setState(() => _pressed = true);
    widget.onHoldStart();
  }

  void _end() {
    if (!_pressed) return;
    setState(() => _pressed = false);
    widget.onHoldEnd();
  }

  @override
  Widget build(BuildContext context) {
    final child = GestureDetector(
      onTapDown: (_) => _start(),
      onTapUp: (_) => _end(),
      onTapCancel: _end,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 80),
        height: widget.height,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
          color: _pressed
              ? widget.accent.withValues(alpha: 0.25)
              : BroadcastColors.bgCard,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: _pressed ? widget.accent : BroadcastColors.border,
            width: _pressed ? 1.8 : 1.0,
          ),
        ),
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (widget.icon != null)
                  Icon(
                    widget.icon,
                    size: 18,
                    color: _pressed
                        ? widget.accent
                        : BroadcastColors.textPrimary,
                  ),
                if (widget.icon != null && widget.label != null)
                  const SizedBox(width: 4),
                if (widget.label != null)
                  Text(
                    widget.label!,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: _pressed
                          ? widget.accent
                          : BroadcastColors.textPrimary,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    if (widget.tooltip != null) {
      return Tooltip(message: widget.tooltip!, child: child);
    }
    return child;
  }
}

class _PtzCameraConfigSheet extends StatefulWidget {
  final GoStreamController controller;
  final PtzController ptz;
  final PtzCameraProfile profile;

  const _PtzCameraConfigSheet({
    required this.controller,
    required this.ptz,
    required this.profile,
  });

  @override
  State<_PtzCameraConfigSheet> createState() => _PtzCameraConfigSheetState();
}

class _PtzCameraConfigSheetState extends State<_PtzCameraConfigSheet> {
  late TextEditingController _nameCtrl;
  late TextEditingController _hostCtrl;
  late TextEditingController _portCtrl;
  late TextEditingController _userCtrl;
  late TextEditingController _passCtrl;
  late TextEditingController _onvifPathCtrl;
  late TextEditingController _onvifTokenCtrl;
  late PtzProtocolType _protocol;
  late int _cameraAddress;
  int? _linkedSourceId;
  late bool _invertPan;
  late bool _invertTilt;

  @override
  void initState() {
    super.initState();
    final p = widget.profile;
    _nameCtrl = TextEditingController(text: p.name);
    _hostCtrl = TextEditingController(text: p.host);
    _portCtrl = TextEditingController(text: p.port.toString());
    _userCtrl = TextEditingController(text: p.username);
    _passCtrl = TextEditingController(text: p.password);
    _onvifPathCtrl = TextEditingController(text: p.onvifPath);
    _onvifTokenCtrl = TextEditingController(text: p.onvifProfileToken);
    _protocol = p.protocol;
    _cameraAddress = p.cameraAddress;
    _linkedSourceId = p.linkedSourceId;
    _invertPan = p.invertPan;
    _invertTilt = p.invertTilt;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _hostCtrl.dispose();
    _portCtrl.dispose();
    _userCtrl.dispose();
    _passCtrl.dispose();
    _onvifPathCtrl.dispose();
    _onvifTokenCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.controller.state;
    final linkChoices = <int?>[null, ...s.inputSources];

    return Container(
      decoration: const BoxDecoration(
        color: BroadcastColors.bgPanel,
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        top: 16,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 20,
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            SectionHeader(
              title: 'Konfigurasi PTZ Slot #${widget.profile.slot}',
              icon: Icons.videocam_rounded,
              accent: BroadcastColors.accentCyan,
            ),
            const SizedBox(height: 12),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    controller: _nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Nama Kamera',
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField<int?>(
                    initialValue: linkChoices.contains(_linkedSourceId)
                        ? _linkedSourceId
                        : null,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Link GoStream Input',
                      isDense: true,
                    ),
                    items: linkChoices
                        .map(
                          (int? src) => DropdownMenuItem<int?>(
                            value: src,
                            child: Text(
                              src == null
                                  ? 'Tidak terhubung'
                                  : GoStreamSourceId.shortLabel(
                                      src,
                                      s.customSourceNames,
                                    ),
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (int? v) => setState(() => _linkedSourceId = v),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<PtzProtocolType>(
              initialValue: _protocol,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Protokol PTZ',
                isDense: true,
              ),
              items: PtzProtocolType.values
                  .map(
                    (PtzProtocolType t) => DropdownMenuItem<PtzProtocolType>(
                      value: t,
                      child: Text(t.label),
                    ),
                  )
                  .toList(),
              onChanged: (PtzProtocolType? next) {
                if (next == null) return;
                setState(() {
                  _protocol = next;
                  _portCtrl.text = next.defaultPort.toString();
                });
              },
            ),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(
                  flex: 2,
                  child: TextField(
                    controller: _hostCtrl,
                    decoration: const InputDecoration(
                      labelText: 'IP Kamera (LAN)',
                      hintText: '192.168.1.91',
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _portCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Port',
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: DropdownButtonFormField<int>(
                    initialValue: _cameraAddress,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Addr',
                      isDense: true,
                    ),
                    items: List<DropdownMenuItem<int>>.generate(
                      7,
                      (int i) => DropdownMenuItem<int>(
                        value: i + 1,
                        child: Text('${i + 1}'),
                      ),
                    ),
                    onChanged: (int? v) {
                      if (v != null) setState(() => _cameraAddress = v);
                    },
                  ),
                ),
              ],
            ),
            if (_protocol == PtzProtocolType.onvif ||
                _protocol == PtzProtocolType.httpCgi) ...<Widget>[
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Expanded(
                    child: TextField(
                      controller: _userCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Username',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _passCtrl,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Password',
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            if (_protocol == PtzProtocolType.onvif) ...<Widget>[
              const SizedBox(height: 10),
              Row(
                children: <Widget>[
                  Expanded(
                    flex: 2,
                    child: TextField(
                      controller: _onvifPathCtrl,
                      decoration: const InputDecoration(
                        labelText: 'ONVIF PTZ Path',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: _onvifTokenCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Profile Token',
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 6),
            BroadcastSwitchTile(
              title: const Text('Invert Pan (Kiri/Kanan terbalik)'),
              value: _invertPan,
              onChanged: (bool v) => setState(() => _invertPan = v),
            ),
            BroadcastSwitchTile(
              title: const Text('Invert Tilt (Atas/Bawah / Ceiling Mount)'),
              value: _invertTilt,
              onChanged: (bool v) => setState(() => _invertTilt = v),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () {
                  final parsedPort =
                      int.tryParse(_portCtrl.text.trim()) ??
                      _protocol.defaultPort;
                  widget.ptz.updateCameraProfile(
                    widget.profile.copyWith(
                      name: _nameCtrl.text.trim().isEmpty
                          ? 'CAM ${widget.profile.slot}'
                          : _nameCtrl.text.trim(),
                      linkedSourceId: _linkedSourceId,
                      clearLinkedSource: _linkedSourceId == null,
                      host: _hostCtrl.text.trim(),
                      port: parsedPort,
                      protocol: _protocol,
                      cameraAddress: _cameraAddress,
                      username: _userCtrl.text.trim(),
                      password: _passCtrl.text,
                      onvifPath: _onvifPathCtrl.text.trim().isEmpty
                          ? '/onvif/ptz_service'
                          : _onvifPathCtrl.text.trim(),
                      onvifProfileToken: _onvifTokenCtrl.text.trim().isEmpty
                          ? 'Profile_1'
                          : _onvifTokenCtrl.text.trim(),
                      invertPan: _invertPan,
                      invertTilt: _invertTilt,
                    ),
                  );
                  Navigator.of(context).pop();
                },
                icon: const Icon(Icons.save_rounded),
                label: const Text('Simpan Konfigurasi Kamera PTZ'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _PtzDiscoverySheet extends StatelessWidget {
  final PtzController ptz;
  final String subnetHint;

  const _PtzDiscoverySheet({required this.ptz, required this.subnetHint});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: ptz,
      builder: (BuildContext context, _) {
        return Container(
          decoration: const BoxDecoration(
            color: BroadcastColors.bgPanel,
            borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
          ),
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              SectionHeader(
                title: 'Scan Kamera PTZ di Jaringan LAN',
                icon: Icons.radar_rounded,
                accent: BroadcastColors.accentCyan,
                trailing: FilledButton.tonal(
                  onPressed: ptz.isDiscovering
                      ? null
                      : () => ptz.discoverCameras(subnetHint: subnetHint),
                  child: const Text('Scan Ulang'),
                ),
              ),
              const SizedBox(height: 8),
              if (ptz.isDiscovering)
                LinearProgressIndicator(value: ptz.discoveryProgress),
              const SizedBox(height: 6),
              Text(
                ptz.discoveryStatus,
                style: const TextStyle(
                  fontSize: 12,
                  color: BroadcastColors.textMuted,
                ),
              ),
              const SizedBox(height: 12),
              if (ptz.discoveredCameras.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Text(
                    'Belum ada kamera terdeteksi. Pastikan kamera PTZ berada di subnet Wi-Fi/LAN yang sama, atau ketuk "Setup Cam" untuk memasukkan IP Sony VISCA UDP (52381) / VISCA UDP (1259) secara manual.',
                    style: TextStyle(
                      fontSize: 12,
                      color: BroadcastColors.textMuted,
                    ),
                  ),
                )
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 260),
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: ptz.discoveredCameras.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 6),
                    itemBuilder: (BuildContext ctx, int idx) {
                      final d = ptz.discoveredCameras[idx];
                      return Material(
                        color: BroadcastColors.bgCard,
                        borderRadius: BorderRadius.circular(10),
                        child: ListTile(
                          dense: true,
                          leading: const Icon(
                            Icons.videocam_rounded,
                            color: BroadcastColors.accentCyan,
                          ),
                          title: Text(d.name),
                          subtitle: Text(
                            '${d.host}:${d.port} • ${d.discoveryMethod}',
                          ),
                          trailing: FilledButton.tonal(
                            onPressed: () {
                              ptz.applyDiscoveredCameraToActiveSlot(d);
                              Navigator.of(context).pop();
                            },
                            child: Text('Assign ${ptz.activeCamera.name}'),
                          ),
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
