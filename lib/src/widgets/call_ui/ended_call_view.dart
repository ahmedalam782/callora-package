// Screen shown when a call has ended.

import 'package:material_ui/material_ui.dart';

import '../../models/call_branding.dart';
import '../../models/call_labels.dart';
import 'call_orbit_badge.dart';
import 'call_palette.dart';
import 'call_backdrop.dart';
import 'call_header.dart';
import 'call_profile_section.dart';
import 'call_status_text.dart';
import 'call_dock.dart';
import 'call_duration_chip.dart';

/// Shown after the call ends: portrait, "Call ended", the duration, and a
/// dock with a Close pill (and Call again when available).
class EndedCallView extends StatelessWidget {
  const EndedCallView({
    super.key,
    required this.name,
    required this.duration,
    required this.palette,
    required this.onClose,
    this.onCallAgain,
    this.branding,
    this.imageUrl,
  });

  final String name;
  final String duration;
  final CallPalette palette;
  final CallBranding? branding;
  final String? imageUrl;
  final VoidCallback onClose;
  final VoidCallback? onCallAgain;

  @override
  Widget build(BuildContext context) {
    final labels = CallLabels.current;
    final effectiveBranding = branding ?? CallBranding.current;
    final effectivePalette = palette.withBranding(effectiveBranding);
    final fontFamily = effectiveBranding.fontFamily;

    Widget pill(String text, VoidCallback onTap, {bool primary = true}) {
      return Semantics(
        button: true,
        label: text,
        excludeSemantics: true,
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: Container(
            height: 56,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(28),
              color: primary ? effectivePalette.text : effectivePalette.control,
            ),
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontFamily: fontFamily,
                color:
                    primary ? effectivePalette.ground : effectivePalette.text,
                fontSize: 17,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      );
    }

    return CallBackdrop(
      imageUrl: imageUrl,
      seed: name,
      palette: effectivePalette,
      child: Column(
        children: [
          const SizedBox(height: 16),
          CallHeader(
            palette: effectivePalette,
            branding: effectiveBranding,
          ),
          Expanded(
            child: Center(
              child: CallProfileSection(
                name: name,
                palette: effectivePalette,
                branding: effectiveBranding,
                imageUrl: imageUrl,
                badge: CallOrbitBadge.none,
                status: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CallStatusText(
                      labels.callEnded,
                      palette: effectivePalette,
                      fontFamily: fontFamily,
                    ),
                    const SizedBox(height: 14),
                    CallDurationChip(
                      duration,
                      fontFamily: fontFamily,
                      showDot: false,
                      color: effectivePalette.text,
                      fontSize: 40,
                    ),
                  ],
                ),
              ),
            ),
          ),
          Align(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints:
                  const BoxConstraints(maxWidth: callControlsMaxWidth + 48),
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                    24, 0, 24, isShortCallScreen(context) ? 8 : 28),
                child: isShortCallScreen(context) && onCallAgain != null
                    // Side by side: there is no height for two rows.
                    ? Row(
                        children: [
                          Expanded(child: pill(labels.callAgain, onCallAgain!)),
                          const SizedBox(width: 12),
                          Expanded(
                            child: pill(labels.close, onClose, primary: false),
                          ),
                        ],
                      )
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (onCallAgain != null) ...[
                            pill(labels.callAgain, onCallAgain!),
                            const SizedBox(height: 12),
                          ],
                          pill(
                            labels.close,
                            onClose,
                            primary: onCallAgain == null,
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
