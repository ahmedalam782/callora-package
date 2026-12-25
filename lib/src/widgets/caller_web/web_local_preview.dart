// Your own camera on the web call, or an icon when there is no camera.
import 'package:avatar_glow/avatar_glow.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:material_ui/material_ui.dart';

class WebLocalPreview extends StatelessWidget {
  const WebLocalPreview({
    super.key,
    required this.renderer,
    required this.hasVideo,
    required this.mirror,
  });

  final RTCVideoRenderer renderer;
  final bool hasVideo;
  final bool mirror;

  @override
  Widget build(BuildContext context) {
    if (hasVideo) {
      return SizedBox(
        height: 225,
        width: 400,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: RTCVideoView(
            renderer,
            mirror: mirror,
            objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitContain,
          ),
        ),
      );
    }
    return Container(
      height: 225,
      width: 400,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        color: Colors.grey.shade300,
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AvatarGlow(
            animate: true,
            glowColor: Colors.blue,
            glowRadiusFactor: 0.4,
            child: Material(
              shape: const CircleBorder(),
              child: CircleAvatar(
                backgroundColor: Colors.grey[100],
                radius: 50,
                child: const Icon(
                  Icons.person_rounded,
                  size: 50,
                  color: Colors.grey,
                ),
              ),
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }
}
