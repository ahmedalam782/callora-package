// A thin circle around the avatar (the "voice orbit").
import 'package:material_ui/material_ui.dart';

class OrbitRing extends StatelessWidget {
  const OrbitRing({
    super.key,
    required this.size,
    required this.color,
    this.scale = 1,
  });

  final double size;
  final Color color;

  /// Grows a little while the call is ringing.
  final double scale;

  @override
  Widget build(BuildContext context) {
    return Transform.scale(
      scale: scale,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(color: color, width: 1),
        ),
      ),
    );
  }
}
