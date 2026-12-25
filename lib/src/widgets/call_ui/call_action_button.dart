// The big round buttons of a call: answer, decline, hang up.

import 'package:material_ui/material_ui.dart';

import 'call_colors.dart';
import 'call_palette.dart';

class CallActionButton extends StatelessWidget {
  const CallActionButton({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
    required this.palette,
    this.labelColor,
    this.assetName,
    this.fontFamily,
    this.size = 68,
    this.showLabel = true,
    this.width,
  });

  final IconData icon;
  final String label;
  final Color color;
  final Color? labelColor;

  final String? assetName;
  final String? fontFamily;
  final VoidCallback? onTap;
  final CallPalette palette;
  final double size;

  /// Draws the name under the button. It is always read aloud.
  final bool showLabel;

  /// Width of the column that holds the button and its name.
  final double? width;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Opacity(
          opacity: enabled ? 1 : 0.5,
          child: SizedBox(
            width: width ?? (size < 84 ? 84 : size),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: size,
                  height: size,
                  decoration:
                      BoxDecoration(shape: BoxShape.circle, color: color),
                  child: Icon(icon, size: size * 0.42, color: Colors.white),
                ),
                if (showLabel) ...[
                  const SizedBox(height: 8),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: fontFamily,
                      color: labelColor ?? palette.text,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class HangUpPillButton extends StatelessWidget {
  const HangUpPillButton({
    super.key,
    required this.label,
    required this.palette,
    required this.onTap,
  });

  final String label;
  final CallPalette palette;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return CallActionButton(
      icon: Icons.call_end_rounded,
      label: label,
      color: CallColors.declineRed,
      palette: palette,
      onTap: onTap,
    );
  }
}
