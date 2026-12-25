// One bar of the live-voice wave badge.
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

class VoiceCapsule extends StatelessWidget {
  const VoiceCapsule({
    super.key,
    required this.progress,
    required this.index,
    required this.maxHeight,
    required this.active,
  });

  /// Animation position, 0..1.
  final double progress;
  final int index;
  final double maxHeight;

  /// `false` (muted): the bar rests at its smallest height.
  final bool active;

  @override
  Widget build(BuildContext context) {
    final double height;
    if (!active) {
      height = 5;
    } else {
      final phase = (progress * 2 * math.pi) + (index * 0.85);
      final wave = 0.5 + 0.5 * math.sin(phase);
      final minHeight = math.max(5.0, maxHeight * 0.42);
      height = minHeight + (maxHeight - minHeight) * wave;
    }
    return Container(
      width: 4,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(2),
        gradient: const LinearGradient(
          colors: [Colors.white, Color(0xFFFFFDFB), Color(0xFFCDBDBD)],
          stops: [0.0, 0.48, 1.0],
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x2E380008),
            offset: Offset(0.5, 1),
            blurRadius: 1.4,
          ),
        ],
      ),
    );
  }
}
