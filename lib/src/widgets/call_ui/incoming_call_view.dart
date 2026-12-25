// Screen shown while a call is ringing for this user.

import 'package:material_ui/material_ui.dart';

import '../../models/call_branding.dart';
import '../../models/call_labels.dart';
import 'call_colors.dart';
import 'call_orbit_badge.dart';
import 'call_palette.dart';
import 'call_backdrop.dart';
import 'call_header.dart';
import 'call_profile_section.dart';
import 'call_status_text.dart';
import 'call_dock.dart';
import 'call_action_button.dart';

/// Incoming call screen: top line, pulsing portrait with name and status, and
/// a dock with Decline / Accept.
class IncomingCallView extends StatelessWidget {
  const IncomingCallView({
    super.key,
    required this.name,
    required this.palette,
    required this.onAccept,
    required this.onDecline,
    this.branding,
    this.imageUrl,
    this.isVideo = false,
    this.busy = false,
  });

  final String name;
  final CallPalette palette;
  final CallBranding? branding;
  final String? imageUrl;
  final VoidCallback onAccept;
  final VoidCallback onDecline;
  final bool isVideo;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final labels = CallLabels.current;
    final effectiveBranding = branding ?? CallBranding.current;
    final effectivePalette = palette.withBranding(effectiveBranding);
    final fontFamily = effectiveBranding.fontFamily;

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
            isVideo: isVideo,
          ),
          Expanded(
            child: Center(
              child: CallProfileSection(
                name: name,
                palette: effectivePalette,
                branding: effectiveBranding,
                imageUrl: imageUrl,
                pulsing: true,
                badge: CallOrbitBadge.incoming,
                status: CallStatusText(
                  labels.incomingCall,
                  palette: effectivePalette,
                  fontFamily: fontFamily,
                ),
              ),
            ),
          ),
          Padding(
            padding:
                EdgeInsets.only(bottom: isShortCallScreen(context) ? 8 : 28),
            child: CallDock(
              expand: true,
              padding: const EdgeInsets.symmetric(horizontal: 24),
              children: [
                CallActionButton(
                  icon: Icons.call_end_rounded,
                  label: labels.decline,
                  color: CallColors.declineRed,
                  size: 76,
                  palette: effectivePalette,
                  onTap: busy ? null : onDecline,
                ),
                CallActionButton(
                  icon: isVideo ? Icons.videocam_rounded : Icons.call_rounded,
                  label: labels.accept,
                  color: CallColors.answerGreen,
                  size: 76,
                  palette: effectivePalette,
                  onTap: busy ? null : onAccept,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
