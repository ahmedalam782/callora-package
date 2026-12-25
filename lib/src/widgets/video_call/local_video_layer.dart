// Your own camera as the big picture (after swapping the two pictures).
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:material_ui/material_ui.dart';

class LocalVideoLayer extends StatelessWidget {
  const LocalVideoLayer({
    super.key,
    required this.renderer,
    required this.mirror,
  });

  final RTCVideoRenderer renderer;

  /// Mirrored for the front camera, like a mirror.
  final bool mirror;

  @override
  Widget build(BuildContext context) {
    return RTCVideoView(
      renderer,
      mirror: mirror,
      objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
    );
  }
}
