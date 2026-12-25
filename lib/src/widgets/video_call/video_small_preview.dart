// The framed small picture: your own camera, or the other person when the two
// pictures are swapped. Tap it to swap.
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:material_ui/material_ui.dart';

import 'video_call_constants.dart';
import 'video_flip_button.dart';

class VideoSmallPreview extends StatelessWidget {
  const VideoSmallPreview({
    super.key,
    required this.renderer,
    required this.showVideo,
    required this.mirror,
    required this.tag,
    required this.placeholderIcon,
    this.flipLabel,
    this.onSwitchCamera,
  });

  final RTCVideoRenderer renderer;

  /// `false`: show [placeholderIcon] instead of the picture.
  final bool showVideo;
  final bool mirror;

  /// The small name in the corner ("You", or the other person's name).
  final String tag;
  final IconData placeholderIcon;

  /// With [onSwitchCamera], shows the flip-camera button (your own camera only).
  final String? flipLabel;
  final VoidCallback? onSwitchCamera;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: videoSelfWidth,
      height: videoSelfHeight,
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(24),
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 28,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(22),
        child: Stack(
          fit: StackFit.expand,
          children: [
            const ColoredBox(color: Color(0xFF2B333D)),
            if (showVideo)
              RTCVideoView(
                renderer,
                mirror: mirror,
                objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
              )
            else
              Center(
                child: Icon(placeholderIcon, color: Colors.white54, size: 30),
              ),
            PositionedDirectional(
              start: 10,
              top: 8,
              child: Text(
                tag,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  shadows: [Shadow(color: Colors.black54, blurRadius: 4)],
                ),
              ),
            ),
            if (onSwitchCamera != null && flipLabel != null)
              PositionedDirectional(
                end: 8,
                bottom: 8,
                child: VideoFlipButton(
                  label: flipLabel!,
                  onTap: onSwitchCamera!,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
