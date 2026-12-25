// Screen shown during a voice call.

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';

import '../../models/call_branding.dart';
import '../../models/call_labels.dart';
import '../../voice_activity.dart';
import 'call_orbit_badge.dart';
import 'call_palette.dart';
import 'call_backdrop.dart';
import 'call_header.dart';
import 'call_profile_section.dart';
import 'call_status_text.dart';
import 'call_duration_chip.dart';
import 'call_dock.dart';
import 'call_control.dart';
import 'call_action_button.dart';
import 'call_voice_bars.dart';

/// Active voice call: portrait, name, live timer chip, and a dock with
/// Speaker, Mute and End.
class ActiveCallView extends StatelessWidget {
  const ActiveCallView({
    super.key,
    required this.name,
    required this.duration,
    required this.palette,
    required this.isAudioOn,
    required this.isSpeakerOn,
    required this.onToggleMic,
    required this.onToggleSpeaker,
    required this.onEndCall,
    this.branding,
    this.imageUrl,
    this.voice,
    this.reconnecting = false,
    this.connecting = false,
  });

  /// The other side's connection dropped: shows "Reconnecting…" in place of the
  /// timer (the server ends the call if they do not return within 10 s).
  final bool reconnecting;

  /// Answered but not connected yet: shows "Connecting…" in place of the timer.
  final bool connecting;

  /// Who is talking, from [VoiceActivity]; the bars show it live.
  final ValueListenable<VoiceState>? voice;

  final String name;
  final String duration;
  final CallPalette palette;
  final CallBranding? branding;
  final String? imageUrl;
  final bool isAudioOn;
  final bool isSpeakerOn;
  final VoidCallback onToggleMic;
  final VoidCallback onToggleSpeaker;
  final VoidCallback onEndCall;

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
          ),
          Expanded(
            child: Center(
              child: CallProfileSection(
                name: name,
                palette: effectivePalette,
                branding: effectiveBranding,
                imageUrl: imageUrl,
                badge: CallOrbitBadge.liveVoice,
                voiceActive: isAudioOn,
                voice: voice,
                status: reconnecting
                    ? CallDurationChip(
                        labels.reconnecting,
                        fontFamily: fontFamily,
                        showDot: false,
                        color: const Color(0xFF4A2F00),
                        background: const Color(0xFFFFE7B3),
                      )
                    : Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          CallStatusText(
                            connecting ? labels.connecting : duration,
                            palette: effectivePalette,
                            fontFamily: fontFamily,
                            tabular: true,
                            showConnectedDot: !connecting,
                          ),
                          if (voice != null) ...[
                            const SizedBox(height: 12),
                            ValueListenableBuilder<VoiceState>(
                              valueListenable: voice!,
                              builder: (_, state, __) => CallVoiceBars(
                                state: state,
                                compact: true,
                                background: effectivePalette.glow,
                              ),
                            ),
                          ],
                        ],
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
                CallControl(
                  icon: isAudioOn ? Icons.mic_rounded : Icons.mic_off_rounded,
                  label: isAudioOn ? labels.mute : labels.unmute,
                  active: !isAudioOn,
                  palette: effectivePalette,
                  onTap: onToggleMic,
                ),
                HangUpPillButton(
                  label: labels.end,
                  palette: effectivePalette,
                  onTap: onEndCall,
                ),
                CallControl(
                  icon: Icons.volume_up_rounded,
                  label: labels.speaker,
                  active: isSpeakerOn,
                  palette: effectivePalette,
                  onTap: onToggleSpeaker,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
