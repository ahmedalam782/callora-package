// Avatar, name and status line, shared by the call screens.

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';

import '../../models/call_branding.dart';
import '../../voice_activity.dart';
import 'call_orbit_badge.dart';
import 'call_palette.dart';
import 'call_avatar.dart';

/// Center profile block shared by all call screens, laid out like the phone's
/// own call screen: round photo, contact name, then the call status / timer.
class CallProfileSection extends StatelessWidget {
  const CallProfileSection({
    super.key,
    required this.name,
    required this.palette,
    required this.status,
    this.branding,
    this.imageUrl,
    this.pulsing = false,
    this.badge = CallOrbitBadge.none,
    this.voiceActive = true,
    this.voice,
  });

  final ValueListenable<VoiceState>? voice;
  final String name;
  final CallPalette palette;
  final Widget status;
  final CallBranding? branding;
  final String? imageUrl;
  final bool pulsing;
  final CallOrbitBadge badge;
  final bool voiceActive;

  @override
  Widget build(BuildContext context) {
    final effectiveBranding = branding ?? CallBranding.current;
    final effectivePalette = palette.withBranding(effectiveBranding);
    final fontFamily = effectiveBranding.fontFamily;

    return LayoutBuilder(builder: (context, constraints) {
      final width =
          constraints.maxWidth.isFinite ? constraints.maxWidth : 402.0;
      final height = constraints.maxHeight;
      final title = Text(
        name,
        textAlign: TextAlign.center,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontFamily: fontFamily,
          color: effectivePalette.text,
          fontSize: 32,
          fontWeight: FontWeight.w800,
          height: 1.15,
        ),
      );
      CallAvatar avatar(double size) => CallAvatar(
            name: name,
            palette: effectivePalette,
            branding: effectiveBranding,
            imageUrl: imageUrl,
            pulsing: pulsing,
            badge: badge,
            voiceActive: voiceActive,
            size: size,
            showOrbit: false,
            voice: voice,
          );
      // Sideways: the picture beside the name, not shrunk to fit above it.
      if (height.isFinite && height < 330 && width > 500) {
        return FittedBox(
          fit: BoxFit.scaleDown,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                avatar((height * 0.72).clamp(72.0, 150.0)),
                const SizedBox(width: 32),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 360),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [title, const SizedBox(height: 10), status],
                  ),
                ),
              ],
            ),
          ),
        );
      }
      return FittedBox(
        fit: BoxFit.scaleDown,
        child: SizedBox(
          width: width,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                avatar(200),
                const SizedBox(height: 14),
                title,
                const SizedBox(height: 12),
                status,
              ],
            ),
          ),
        ),
      );
    });
  }
}
