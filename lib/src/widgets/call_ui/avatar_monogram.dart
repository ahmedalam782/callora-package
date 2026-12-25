// Initials (or a person icon) on a brand-coloured disc: the default portrait.
import 'package:material_ui/material_ui.dart';

import '../../models/call_branding.dart';
import '../call_photo.dart';
import 'call_palette.dart';
import 'call_text_utils.dart';

/// The portrait drawn when there is no photo: initials on a gradient.
class AvatarMonogram extends StatelessWidget {
  const AvatarMonogram({
    super.key,
    required this.name,
    required this.portraitSize,
    required this.palette,
    required this.branding,
    required this.showOrbit,
  });

  final String name;
  final double portraitSize;
  final CallPalette palette;
  final CallBranding branding;
  final bool showOrbit;

  @override
  Widget build(BuildContext context) {
    if (CallPhotoCheck.callLogoBuilder != null) {
      return CallPhotoCheck.callLogoBuilder!(portraitSize);
    }

    if (palette.usesDefaultBackground && !showOrbit) {
      return ColoredBox(
        color: palette.control,
        child: Center(
          child: Text(
            initialsOf(name),
            style: TextStyle(
              fontFamily: branding.fontFamily,
              color: palette.text,
              fontSize: portraitSize * 0.32,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      );
    }
    final initials = initialsOf(name);
    final hasInitials = initials != '?';
    final baseBg = palette.isDark
        ? [
            palette.glow.withValues(alpha: 0.45),
            palette.accentDeep.withValues(alpha: 0.85),
          ]
        : const [
            Color(0xFFFFF4F6),
            Color(0xFFF7D7DF),
            Color(0xFFEDC0CC),
          ];

    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: baseBg,
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Soft luminous highlight orb at the top-left for depth.
          Positioned(
            top: -portraitSize * 0.16,
            left: -portraitSize * 0.14,
            child: Container(
              width: portraitSize * 0.72,
              height: portraitSize * 0.72,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    Colors.white
                        .withValues(alpha: palette.isDark ? 0.18 : 0.78),
                    Colors.white.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),
          // Subtle accent glow at bottom-right.
          Positioned(
            bottom: -portraitSize * 0.18,
            right: -portraitSize * 0.12,
            child: Container(
              width: portraitSize * 0.62,
              height: portraitSize * 0.62,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    palette.glow
                        .withValues(alpha: palette.isDark ? 0.35 : 0.14),
                    palette.glow.withValues(alpha: 0.0),
                  ],
                ),
              ),
            ),
          ),
          // Crisp translucent inner halo ring.
          Padding(
            padding: const EdgeInsets.all(5.5),
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white
                      .withValues(alpha: palette.isDark ? 0.22 : 0.70),
                  width: 1.5,
                ),
              ),
            ),
          ),
          // Centered monogram or person icon.
          Center(
            child: hasInitials
                ? Text(
                    initials,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontFamily: branding.fontFamily,
                      color: palette.isDark ? Colors.white : palette.accentDeep,
                      fontSize: portraitSize * 0.34,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.0,
                      shadows: [
                        Shadow(
                          color: (palette.isDark ? Colors.black : Colors.white)
                              .withValues(alpha: 0.45),
                          offset: const Offset(0, 1),
                          blurRadius: 3,
                        ),
                      ],
                    ),
                  )
                : Icon(
                    Icons.person_rounded,
                    size: portraitSize * 0.44,
                    color: palette.isDark ? Colors.white : palette.accentDeep,
                  ),
          ),
        ],
      ),
    );
  }
}
