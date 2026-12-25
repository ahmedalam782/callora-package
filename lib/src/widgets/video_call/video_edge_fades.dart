// Dark fades under the name (top) and under the controls (bottom).
import 'package:material_ui/material_ui.dart';

class VideoEdgeFades extends StatelessWidget {
  const VideoEdgeFades({super.key});

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        _Fade(
          top: true,
          height: 180,
          strength: 0.38,
        ),
        _Fade(
          top: false,
          height: 300,
          strength: 0.45,
        ),
      ],
    );
  }
}

class _Fade extends StatelessWidget {
  const _Fade({
    required this.top,
    required this.height,
    required this.strength,
  });

  final bool top;
  final double height;
  final double strength;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: top ? 0 : null,
      bottom: top ? null : 0,
      left: 0,
      right: 0,
      height: height,
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: top ? Alignment.topCenter : Alignment.bottomCenter,
            end: top ? Alignment.bottomCenter : Alignment.topCenter,
            colors: [
              Colors.black.withValues(alpha: strength),
              Colors.black.withValues(alpha: 0),
            ],
          ),
        ),
      ),
    );
  }
}
