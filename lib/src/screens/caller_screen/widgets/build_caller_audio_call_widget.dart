import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';

import '../../../../callora.dart';
import '../../../voice_activity.dart';

class CallerAudioCallUI extends StatelessWidget {
  final String receiverName;
  final String duration;
  final VoidCallback onEndCall;
  final VoidCallback onToggleMic;
  final VoidCallback onToggleSpeaker;
  final bool isAudioOn;
  final bool isSpeakerOn;
  final CallerTheme? callerTheme;
  final CallBranding? branding;
  final String? imageUrl;
  final ValueListenable<VoiceState>? voice;
  final bool reconnecting;
  final bool connecting;

  const CallerAudioCallUI({
    super.key,
    required this.receiverName,
    required this.duration,
    required this.onEndCall,
    required this.onToggleMic,
    required this.onToggleSpeaker,
    required this.isAudioOn,
    required this.isSpeakerOn,
    this.callerTheme,
    this.branding,
    this.imageUrl,
    this.voice,
    this.reconnecting = false,
    this.connecting = false,
  });

  @override
  Widget build(BuildContext context) {
    return ActiveCallView(
      name: receiverName,
      duration: duration,
      palette: CallPalette.caller(
          brightness: MediaQuery.platformBrightnessOf(context),
          callerTheme,
          branding: branding),
      branding: branding,
      imageUrl: imageUrl,
      isAudioOn: isAudioOn,
      isSpeakerOn: isSpeakerOn,
      onToggleMic: onToggleMic,
      onToggleSpeaker: onToggleSpeaker,
      onEndCall: onEndCall,
      voice: voice,
      reconnecting: reconnecting,
      connecting: connecting,
    );
  }
}
