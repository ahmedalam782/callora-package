// One pulsing dot of the "connecting" badge.
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

class ConnectingPearl extends StatelessWidget {
  const ConnectingPearl(
      {super.key, required this.progress, required this.index});

  /// Animation position, 0..1.
  final double progress;

  /// Which of the three dots (they are out of phase).
  final int index;

  @override
  Widget build(BuildContext context) {
    final phase = (progress * 2 * math.pi) - (index * 0.9);
    final wave = 0.5 + 0.5 * math.sin(phase);
    final scale = 0.72 + 0.36 * wave;
    final opacity = 0.45 + 0.55 * wave;
    return Opacity(
      opacity: opacity.clamp(0.0, 1.0),
      child: Transform.scale(
        scale: scale,
        child: Container(
          width: 7,
          height: 7,
          decoration: const BoxDecoration(
            shape: BoxShape.circle,
            gradient: LinearGradient(
              colors: [Colors.white, Color(0xFFFFFDFB), Color(0xFFCDBDBD)],
              stops: [0.0, 0.48, 1.0],
            ),
            boxShadow: [
              BoxShadow(
                color: Color(0x2E380008),
                offset: Offset(0.5, 1),
                blurRadius: 1.4,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
