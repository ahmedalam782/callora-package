// Small round button that switches between the front and the back camera.
import 'package:material_ui/material_ui.dart';

class VideoFlipButton extends StatelessWidget {
  const VideoFlipButton({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xD10A0E14),
          ),
          child: const Icon(
            Icons.flip_camera_ios_rounded,
            color: Colors.white,
            size: 20,
          ),
        ),
      ),
    );
  }
}
