import 'package:material_ui/material_ui.dart';

class BroadcastColors {
  static const Color bgDeep = Color(0xFF0B0E13);
  static const Color bgPanel = Color(0xFF131821);
  static const Color bgCard = Color(0xFF1A212D);
  static const Color bgElevated = Color(0xFF232C3C);
  static const Color border = Color(0xFF2C374B);

  static const Color pgmRed = Color(0xFFFF2A3C);
  static const Color pgmRedDark = Color(0xFF4B1018);
  static const Color pvwGreen = Color(0xFF1CE07A);
  static const Color pvwGreenDark = Color(0xFF0E3E26);
  static const Color keyAmber = Color(0xFFFFB020);
  static const Color keyAmberDark = Color(0xFF4A330B);
  static const Color accentCyan = Color(0xFF22D3EE);
  static const Color textPrimary = Color(0xFFF3F6FC);
  static const Color textMuted = Color(0xFF8E9BB0);
}

ThemeData buildBroadcastTheme() {
  return ThemeData(
    useMaterial3: true,
    brightness: Brightness.dark,
    scaffoldBackgroundColor: BroadcastColors.bgDeep,
    colorScheme: const ColorScheme.dark(
      primary: BroadcastColors.accentCyan,
      secondary: BroadcastColors.pvwGreen,
      error: BroadcastColors.pgmRed,
      surface: BroadcastColors.bgPanel,
    ),
    cardTheme: CardThemeData(
      color: BroadcastColors.bgPanel,
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: BroadcastColors.border, width: 1),
      ),
    ),
    sliderTheme: const SliderThemeData(
      activeTrackColor: BroadcastColors.accentCyan,
      inactiveTrackColor: BroadcastColors.bgElevated,
      thumbColor: Colors.white,
      overlayColor: Color(0x2822D3EE),
      trackHeight: 4,
    ),
    dividerColor: BroadcastColors.border,
  );
}

/// Tactile illuminated broadcast hardware push button (ATEM / GoStream Deck feel).
class BroadcastPushButton extends StatelessWidget {
  final String label;
  final String? subLabel;
  final bool active;
  final Color activeColor;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double height;
  final IconData? icon;
  final bool compact;

  const BroadcastPushButton({
    super.key,
    required this.label,
    this.subLabel,
    required this.active,
    required this.activeColor,
    this.onTap,
    this.onLongPress,
    this.height = 54,
    this.icon,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final bgTop = active
        ? activeColor.withValues(alpha: 0.92)
        : const Color(0xFF252E3E);
    final bgBottom = active
        ? Color.lerp(activeColor, Colors.black, 0.28)!
        : const Color(0xFF19202C);
    final borderCol = active
        ? Colors.white.withValues(alpha: 0.85)
        : const Color(0xFF354258);
    final fgColor = active
        ? (activeColor.computeLuminance() > 0.45
              ? const Color(0xFF091016)
              : Colors.white)
        : BroadcastColors.textPrimary;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        borderRadius: BorderRadius.circular(9),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 110),
          height: height,
          padding: EdgeInsets.symmetric(
            horizontal: compact ? 6 : 8,
            vertical: compact ? 3 : 4,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(9),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: <Color>[bgTop, bgBottom],
            ),
            border: Border.all(color: borderCol, width: active ? 1.6 : 1.0),
            boxShadow: active
                ? <BoxShadow>[
                    BoxShadow(
                      color: activeColor.withValues(alpha: 0.42),
                      blurRadius: 12,
                      spreadRadius: 0.5,
                    ),
                  ]
                : const <BoxShadow>[
                    BoxShadow(
                      color: Color(0x55000000),
                      blurRadius: 3,
                      offset: Offset(0, 2),
                    ),
                  ],
          ),
          alignment: Alignment.center,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: <Widget>[
                if (icon != null) ...<Widget>[
                  Icon(icon, size: compact ? 14 : 16, color: fgColor),
                  const SizedBox(height: 1),
                ],
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: fgColor,
                    fontWeight: FontWeight.w800,
                    fontSize: compact ? 11.5 : 12.5,
                    letterSpacing: 0.4,
                  ),
                ),
                if (subLabel != null && subLabel!.isNotEmpty)
                  Text(
                    subLabel!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: fgColor.withValues(alpha: 0.78),
                      fontSize: 9.5,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  final String title;
  final IconData icon;
  final Widget? trailing;
  final Color accent;

  const SectionHeader({
    super.key,
    required this.title,
    required this.icon,
    this.trailing,
    this.accent = BroadcastColors.accentCyan,
  });

  @override
  Widget build(BuildContext context) {
    return Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 6,
      children: <Widget>[
        Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 4,
              height: 16,
              decoration: BoxDecoration(
                color: accent,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 8),
            Icon(icon, size: 16, color: accent),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                title.toUpperCase(),
                style: const TextStyle(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 1.0,
                  color: BroadcastColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
        ?trailing,
      ],
    );
  }
}

class LabeledSliderRow extends StatelessWidget {
  final String label;
  final double value;
  final double min;
  final double max;
  final int? divisions;
  final String valueText;
  final ValueChanged<double> onChanged;

  const LabeledSliderRow({
    super.key,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    this.divisions,
    required this.valueText,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final safeVal = value.clamp(min, max);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 96,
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
            child: Slider(
              value: safeVal,
              min: min,
              max: max,
              divisions: divisions,
              onChanged: onChanged,
            ),
          ),
          SizedBox(
            width: 62,
            child: Text(
              valueText,
              textAlign: TextAlign.right,
              style: const TextStyle(
                fontSize: 12,
                fontFamily: 'monospace',
                fontWeight: FontWeight.w700,
                color: BroadcastColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class BroadcastSwitchTile extends StatelessWidget {
  final Widget title;
  final bool value;
  final ValueChanged<bool> onChanged;

  const BroadcastSwitchTile({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: SwitchListTile.adaptive(
        dense: true,
        contentPadding: EdgeInsets.zero,
        title: title,
        value: value,
        onChanged: onChanged,
      ),
    );
  }
}
