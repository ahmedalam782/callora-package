// Initials portrait inside the voice-orbit rings, with its badge.
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';

import '../../models/call_branding.dart';
import '../../voice_activity.dart';
import '../call_photo.dart';
import 'call_orbit_badge.dart';
import 'call_palette.dart';
import 'avatar_monogram.dart';
import 'avatar_photo.dart';
import 'orbit_ring.dart';
import 'orbit_status_badge.dart';

/// Contact portrait inside the two concentric "voice orbit" rings, with a
/// status badge anchored at the bottom-left corner.
class CallAvatar extends StatefulWidget {
  const CallAvatar({
    super.key,
    required this.name,
    required this.palette,
    this.branding,
    this.pulsing = false,
    this.badge = CallOrbitBadge.none,
    this.voiceActive = true,
    this.size = 144,
    this.imageUrl,
    this.showOrbit = true,
    this.voice,
  });

  /// Who is talking; drives the live wave badge on a [CallOrbitBadge.liveVoice]
  /// avatar.
  final ValueListenable<VoiceState>? voice;

  /// Draws the decorative rings and status badge around the portrait. The
  /// native-style call screens turn this off for a plain circular photo.
  final bool showOrbit;

  final String name;
  final CallPalette palette;
  final CallBranding? branding;
  final bool pulsing;
  final CallOrbitBadge badge;

  /// When [badge] is [CallOrbitBadge.liveVoice], animates the 5 voice bars
  /// while `true` (unmuted) and rests them when `false` (muted).
  final bool voiceActive;

  /// Diameter of the inner portrait circle (`144` in Figma; total orbit is
  /// `size * (200 / 144)` = `200`).
  final double size;
  final String? imageUrl;

  @override
  State<CallAvatar> createState() => _CallAvatarState();
}

class _CallAvatarState extends State<CallAvatar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2400),
  );

  bool get _needsAnimation =>
      widget.pulsing ||
      widget.badge == CallOrbitBadge.connecting ||
      (widget.badge == CallOrbitBadge.liveVoice && widget.voiceActive);

  @override
  void initState() {
    super.initState();
    if (_needsAnimation) _controller.repeat();
  }

  @override
  void didUpdateWidget(CallAvatar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_needsAnimation && !_controller.isAnimating) {
      _controller.repeat();
    } else if (!_needsAnimation && _controller.isAnimating) {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final portraitSize = widget.size;
    final orbitSize =
        widget.showOrbit ? portraitSize * (200 / 144) : portraitSize * 1.5;
    final outerRingSize = portraitSize * (198 / 144);
    final innerRingSize = portraitSize * (172 / 144);

    final effectiveBranding = widget.branding ?? CallBranding.current;
    final palette = widget.palette.withBranding(effectiveBranding);

    final outerStroke = palette.usesDefaultCrimson
        ? const Color(0xFFEDC2CC)
        : Color.lerp(Colors.white, palette.glow, 0.24)!;
    final innerStroke = palette.usesDefaultCrimson
        ? const Color(0xFFD8798B)
        : Color.lerp(Colors.white, palette.glow, 0.46)!;

    final url = CallPhotoCheck.showCallPhotos ? widget.imageUrl : null;

    return SizedBox(
      width: orbitSize,
      height: orbitSize,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          final pulseWave = widget.pulsing
              ? 0.5 + 0.5 * math.sin(_controller.value * 2 * math.pi)
              : 0.0;
          return Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              if (widget.showOrbit)
                OrbitRing(
                  size: outerRingSize,
                  scale: 1.0 + pulseWave * 0.025,
                  color: outerStroke.withValues(
                    alpha: widget.pulsing ? 0.65 + 0.35 * pulseWave : 1.0,
                  ),
                ),
              if (widget.showOrbit)
                OrbitRing(
                  size: innerRingSize,
                  scale: 1.0 + pulseWave * 0.014,
                  color: innerStroke.withValues(
                    alpha: widget.pulsing ? 0.72 + 0.28 * pulseWave : 1.0,
                  ),
                ),
              // The plain portrait: one accent ring, and while ringing a soft
              // wave that grows out of it.
              if (!widget.showOrbit && widget.pulsing)
                Builder(builder: (context) {
                  final t = _controller.value;
                  return Opacity(
                    opacity: 0.5 * (1 - t),
                    child: Container(
                      width: portraitSize * (1 + 0.28 * t),
                      height: portraitSize * (1 + 0.28 * t),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: palette.glow,
                      ),
                    ),
                  );
                }),
              child!,
              if (!widget.showOrbit)
                IgnorePointer(
                  child: Container(
                    width: portraitSize + 20,
                    height: portraitSize + 20,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: widget.badge == CallOrbitBadge.connecting
                            ? palette.mutedText.withValues(alpha: 0.5)
                            : palette.glow,
                        width: widget.badge == CallOrbitBadge.liveVoice ? 3 : 2,
                      ),
                    ),
                  ),
                ),
              if (widget.showOrbit && widget.badge != CallOrbitBadge.none)
                Positioned(
                  left: orbitSize * (14 / 200),
                  top: orbitSize * (151 / 200),
                  child: OrbitStatusBadge(
                    palette: palette,
                    badge: widget.badge,
                    progress: _controller.value,
                    voiceActive: widget.voiceActive,
                  ),
                ),
            ],
          );
        },
        child: SizedBox(
          width: portraitSize,
          height: portraitSize,
          child: ClipOval(
            child: ColoredBox(
              color: palette.control,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  AvatarMonogram(
                    name: widget.name,
                    portraitSize: portraitSize,
                    palette: palette,
                    branding: effectiveBranding,
                    showOrbit: widget.showOrbit,
                  ),
                  if (url != null && url.isNotEmpty)
                    AvatarPhoto(url: url, size: portraitSize),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
