// Screen shown while this user is calling.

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
import 'call_control.dart';
import 'call_action_button.dart';

/// Outgoing call screen: portrait with "Calling…", and a dock with Speaker,
/// Mute and Cancel.
class OutgoingCallView extends StatelessWidget {
  const OutgoingCallView({
    super.key,
    required this.name,
    required this.palette,
    required this.onCancel,
    this.branding,
    this.imageUrl,
    this.isVideo = false,
    this.isAudioOn = true,
    this.isSpeakerOn = false,
    this.onToggleMic,
    this.onToggleSpeaker,
  });

  final String name;
  final CallPalette palette;
  final CallBranding? branding;
  final String? imageUrl;
  final VoidCallback onCancel;
  final bool isVideo;
  final bool isAudioOn;
  final bool isSpeakerOn;
  final VoidCallback? onToggleMic;
  final VoidCallback? onToggleSpeaker;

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
                badge: CallOrbitBadge.connecting,
                status: CallStatusText(
                  labels.calling,
                  palette: effectivePalette,
                  fontFamily: fontFamily,
                  animateDots: true,
                ),
              ),
            ),
          ),
          Padding(
            padding:
                EdgeInsets.only(bottom: isShortCallScreen(context) ? 8 : 28),
            child: CallDock(
              expand: true,
              palette: effectivePalette,
              children: [
                if (onToggleSpeaker != null)
                  CallControl(
                    icon: Icons.volume_up_rounded,
                    label: labels.speaker,
                    active: isSpeakerOn,
                    palette: effectivePalette,
                    onTap: onToggleSpeaker,
                  ),
                HangUpPillButton(
                  label: labels.cancel,
                  palette: effectivePalette,
                  onTap: onCancel,
                ),
                if (onToggleMic != null)
                  CallControl(
                    icon: isAudioOn ? Icons.mic_rounded : Icons.mic_off_rounded,
                    label: isAudioOn ? labels.mute : labels.unmute,
                    active: !isAudioOn,
                    palette: effectivePalette,
                    onTap: onToggleMic,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
