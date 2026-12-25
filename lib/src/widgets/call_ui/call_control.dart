// A round toggle button with its name under it (mute, speaker, camera, flip).

import 'package:material_ui/material_ui.dart';

import 'call_palette.dart';

class CallControl extends StatelessWidget {
  const CallControl({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    required this.palette,
    this.active = false,
    this.glyphAsset,
    this.fontFamily,
    this.showLabel = true,
    this.size = 60,
    this.width = 84,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final CallPalette palette;
  final bool active;

  final String? glyphAsset;
  final String? fontFamily;

  /// Draws the name under the button. It is always read aloud.
  final bool showLabel;

  /// Diameter of the round button, and the width of its column.
  final double size;
  final double width;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: active,
      enabled: onTap != null,
      label: label,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: SizedBox(
          width: width,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: size,
                height: size,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: active ? palette.text : palette.ground,
                ),
                child: Icon(
                  icon,
                  size: 26,
                  color: active ? palette.ground : palette.text,
                ),
              ),
              if (showLabel) ...[
                const SizedBox(height: 8),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: fontFamily,
                    color: palette.text,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
