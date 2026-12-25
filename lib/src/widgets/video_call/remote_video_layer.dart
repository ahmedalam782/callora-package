// The other person's video, shown only once real frames arrive.
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:material_ui/material_ui.dart';

class RemoteVideoLayer extends StatelessWidget {
  const RemoteVideoLayer({super.key, required this.remote});

  final RTCVideoRenderer remote;

  @override
  Widget build(BuildContext context) {
    // Shown only once the first frame has a size, so an empty or still
    // decoding stream never paints a flat colour over the backdrop.
    return ValueListenableBuilder<RTCVideoValue>(
      valueListenable: remote,
      builder: (_, value, __) => value.width > 0 && value.height > 0
          ? RTCVideoView(
              remote,
              objectFit: RTCVideoViewObjectFit.RTCVideoViewObjectFitCover,
            )
          : const SizedBox.shrink(),
    );
  }
}
