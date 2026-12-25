// Small status text with an optional coloured dot: the call timer, "Reconnecting".

import 'package:material_ui/material_ui.dart';

import '../../models/call_branding.dart';

class CallDurationChip extends StatelessWidget {
  const CallDurationChip(this.text,
      {super.key,
      this.fontFamily,
      this.showDot = true,
      this.dotColor = const Color(0xFF1E9E62),
      this.color = const Color(0xFFFFFFFF),
      this.background,
      this.fontSize = 20});

  final String text;
  final String? fontFamily;
  final bool showDot;
  final Color dotColor;

  /// Text colour.
  final Color color;

  /// A filled pill behind the text; none draws the text alone.
  final Color? background;

  final double fontSize;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: background == null
          ? EdgeInsets.zero
          : const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: background == null
          ? null
          : BoxDecoration(
              color: background,
              borderRadius: BorderRadius.circular(20),
            ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (showDot) ...[
            Container(
              width: 10,
              height: 10,
              decoration:
                  BoxDecoration(shape: BoxShape.circle, color: dotColor),
            ),
            const SizedBox(width: 8),
          ],
          Flexible(
              child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: fontFamily ?? CallBranding.current.fontFamily,
              color: color,
              fontSize: fontSize,
              fontWeight: FontWeight.w600,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          )),
        ],
      ),
    );
  }
}
