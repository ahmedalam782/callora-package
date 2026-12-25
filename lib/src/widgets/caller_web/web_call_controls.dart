// The control row of the web call: end, microphone, flip camera, camera.
import 'package:material_ui/material_ui.dart';

class WebCallControls extends StatelessWidget {
  const WebCallControls({
    super.key,
    required this.isAudioOn,
    required this.isVideoOn,
    required this.isFrontCameraSelected,
    required this.hasLocalVideo,
    required this.onEnd,
    required this.onToggleMic,
    required this.onSwitchCamera,
    required this.onToggleCamera,
  });

  final bool isAudioOn;
  final bool isVideoOn;
  final bool isFrontCameraSelected;
  final bool hasLocalVideo;
  final VoidCallback onEnd;
  final VoidCallback onToggleMic;
  final VoidCallback onSwitchCamera;
  final VoidCallback onToggleCamera;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 10),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 15),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          _WebControlButton(
            icon: Icons.call_end_rounded,
            color: const Color(0xFFFF6A56),
            onPressed: onEnd,
          ),
          const SizedBox(width: 20),
          _WebControlButton(
            icon: isAudioOn ? Icons.mic_rounded : Icons.mic_off_rounded,
            color: isAudioOn ? Colors.grey.shade500 : Colors.blueGrey,
            onPressed: onToggleMic,
          ),
          const SizedBox(width: 20),
          _WebControlButton(
            icon: Icons.cameraswitch_outlined,
            color:
                isFrontCameraSelected ? Colors.grey.shade500 : Colors.blueGrey,
            onPressed: onSwitchCamera,
          ),
          const SizedBox(width: 20),
          _WebControlButton(
            icon:
                isVideoOn ? Icons.videocam_rounded : Icons.videocam_off_rounded,
            color: isVideoOn ? Colors.grey.shade500 : Colors.blueGrey,
            onPressed: hasLocalVideo ? onToggleCamera : null,
          ),
        ],
      ),
    );
  }
}

/// One round control button.
class _WebControlButton extends StatelessWidget {
  const _WebControlButton({
    required this.icon,
    required this.color,
    required this.onPressed,
  });

  final IconData icon;
  final Color color;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onPressed,
      style: ButtonStyle(
        fixedSize: const WidgetStatePropertyAll(Size(60, 60)),
        backgroundColor: WidgetStatePropertyAll(color),
      ),
      icon: Icon(icon, color: Colors.white, size: 30),
    );
  }
}
