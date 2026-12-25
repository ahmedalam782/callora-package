// The small status pill on the avatar corner (phone, dots, wave or check).
import 'package:material_ui/material_ui.dart';

import 'call_orbit_badge.dart';
import 'call_palette.dart';
import 'connecting_pearl.dart';
import 'voice_capsule.dart';

/// The status pill on the avatar's corner: brand colour, dark rim and white
/// contents, the same look for every state. [progress] (0..1) drives the dots
/// and the wave.
class OrbitStatusBadge extends StatelessWidget {
  const OrbitStatusBadge({
    super.key,
    required this.palette,
    required this.badge,
    required this.progress,
    required this.voiceActive,
  });

  final CallPalette palette;
  final CallOrbitBadge badge;
  final double progress;
  final bool voiceActive;

  @override
  Widget build(BuildContext context) {
    Widget pill(Widget child) => Container(
          width: 66,
          height: 32,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: palette.glow,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: palette.ground, width: 2.5),
          ),
          child: child,
        );

    switch (badge) {
      case CallOrbitBadge.none:
        return const SizedBox.shrink();
      case CallOrbitBadge.incoming:
        return pill(
          const Icon(Icons.call_rounded, color: Colors.white, size: 18),
        );
      case CallOrbitBadge.connecting:
        return pill(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < 3; i++) ...[
                if (i > 0) const SizedBox(width: 5),
                ConnectingPearl(progress: progress, index: i),
              ],
            ],
          ),
        );
      case CallOrbitBadge.liveVoice:
        const baseHeights = <double>[7, 13, 20, 13, 7];
        return pill(
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < baseHeights.length; i++) ...[
                if (i > 0) const SizedBox(width: 3),
                VoiceCapsule(
                    progress: progress,
                    index: i,
                    maxHeight: baseHeights[i],
                    active: voiceActive),
              ],
            ],
          ),
        );
      case CallOrbitBadge.completed:
        return pill(
          const Icon(Icons.check_rounded, color: Colors.white, size: 20),
        );
    }
  }
}
