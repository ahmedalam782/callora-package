// The bar under a video call: camera, microphone, speaker and End.
import 'package:material_ui/material_ui.dart';

import '../../models/call_labels.dart';
import '../call_ui.dart';
import 'video_bar_button.dart';
import 'video_call_constants.dart';

class VideoControlsDock extends StatelessWidget {
  const VideoControlsDock({
    super.key,
    required this.palette,
    required this.isVideoOn,
    required this.isAudioOn,
    required this.isSpeakerOn,
    required this.onToggleCamera,
    required this.onToggleMic,
    required this.onToggleSpeaker,
    required this.onEndCall,
  });

  final CallPalette palette;
  final bool isVideoOn;
  final bool isAudioOn;
  final bool isSpeakerOn;
  final VoidCallback onToggleCamera;
  final VoidCallback onToggleMic;
  final VoidCallback onToggleSpeaker;
  final VoidCallback onEndCall;

  @override
  Widget build(BuildContext context) {
    final labels = CallLabels.current;
    return CallDock(
      expand: true,
      palette: palette,
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 14),
      children: [
        VideoBarButton(
          icon: isVideoOn ? Icons.videocam_rounded : Icons.videocam_off_rounded,
          label: labels.camera,
          active: !isVideoOn,
          palette: palette,
          onTap: onToggleCamera,
        ),
        VideoBarButton(
          icon: isAudioOn ? Icons.mic_rounded : Icons.mic_off_rounded,
          label: isAudioOn ? labels.mute : labels.unmute,
          active: !isAudioOn,
          palette: palette,
          onTap: onToggleMic,
        ),
        VideoBarButton(
          icon:
              isSpeakerOn ? Icons.volume_up_rounded : Icons.volume_down_rounded,
          label: labels.speaker,
          active: isSpeakerOn,
          palette: palette,
          onTap: onToggleSpeaker,
        ),
        CallActionButton(
          icon: Icons.call_end_rounded,
          label: labels.end,
          color: videoEndColor,
          palette: palette,
          size: 56,
          width: 72,
          onTap: onEndCall,
        ),
      ],
    );
  }
}
