import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:material_ui/material_ui.dart';

import '../../../../callora.dart';
import '../../../voice_activity.dart';

class ReceiverAudioCallUI extends StatelessWidget {
  final String callerName;
  final String duration;
  final VoidCallback onEndCall;
  final VoidCallback onToggleMic;
  final VoidCallback onToggleSpeaker;
  final bool isAudioOn;
  final bool isSpeakerOn;
  final ReceiverTheme? receiverTheme;
  final CallBranding? branding;
  final String? imageUrl;
  final ValueListenable<VoiceState>? voice;
  final bool reconnecting;
  final bool connecting;

  const ReceiverAudioCallUI({
    super.key,
    required this.callerName,
    required this.duration,
    required this.onEndCall,
    required this.onToggleMic,
    required this.onToggleSpeaker,
    required this.isAudioOn,
    required this.isSpeakerOn,
    this.receiverTheme,
    this.branding,
    this.imageUrl,
    this.voice,
    this.reconnecting = false,
    this.connecting = false,
  });

  @override
  Widget build(BuildContext context) {
    return ActiveCallView(
      name: callerName,
      duration: duration,
      palette: CallPalette.receiver(
          brightness: MediaQuery.platformBrightnessOf(context),
          receiverTheme,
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
