// One round control of the video call bar (camera, mute, speaker).
import 'package:material_ui/material_ui.dart';

import '../call_ui.dart';

class VideoBarButton extends StatelessWidget {
  const VideoBarButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    required this.palette,
    this.active = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final CallPalette palette;
  final bool active;

  @override
  Widget build(BuildContext context) {
    return CallControl(
      icon: icon,
      label: label,
      active: active,
      palette: palette,
      onTap: onTap,
      size: 56,
      width: 72,
    );
  }
}
