// Who you are in a video call with, and for how long: a pill over the picture.
import 'package:material_ui/material_ui.dart';

import '../call_ui/call_palette.dart';
import '../contact_avatar.dart';

class VideoCallTitle extends StatelessWidget {
  const VideoCallTitle({
    super.key,
    required this.name,
    required this.timerText,
    required this.showDot,
    this.imageUrl,
    this.palette,
  });

  final String name;

  /// The running time, or a word such as "Reconnecting…".
  final String timerText;

  /// A green dot before [timerText]: the call is live.
  final bool showDot;

  final String? imageUrl;

  /// The colours of the screen. Null means the pill is over a picture and is
  /// dark, so it can be read on any picture.
  final CallPalette? palette;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsetsDirectional.fromSTEB(6, 6, 18, 6),
      decoration: BoxDecoration(
        color: palette?.control ?? const Color(0xD10A0E14),
        borderRadius: BorderRadius.circular(40),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ContactAvatar(
            name: name,
            imageUrl: imageUrl,
            size: 44,
            backgroundColor: palette?.ground ?? const Color(0xFF333D4A),
            textColor: palette?.text ?? Colors.white,
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: palette?.text ?? Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (showDot) ...[
                      Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: Color(0xFF3CCB84),
                        ),
                      ),
                      const SizedBox(width: 6),
                    ],
                    Flexible(
                      child: Text(
                        timerText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: palette?.mutedText ?? const Color(0xFFDCE2EA),
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
