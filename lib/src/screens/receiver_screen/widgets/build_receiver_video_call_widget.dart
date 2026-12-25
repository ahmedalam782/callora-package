import 'package:material_ui/material_ui.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../../../../callora.dart';
import '../../../widgets/video_call_view.dart';

class ReceiverVideoCallUI extends StatelessWidget {
  final RTCVideoRenderer? remoteRenderer;
  final RTCVideoRenderer? localRenderer;
  final String callerName;
  final String duration;
  final VoidCallback onEndCall;
  final VoidCallback onToggleMic;
  final VoidCallback onSwitchCamera;
  final VoidCallback onToggleCamera;
  final VoidCallback onToggleSpeaker;
  final bool isAudioOn;
  final bool isVideoOn;
  final bool isFrontCameraSelected;
  final bool isSpeakerOn;
  final bool isRemoteVideoOn;
  final bool isRemoteCameraOn;
  final bool isConnected;
  final bool voiceCall;
  final bool reconnecting;
  final ReceiverTheme? receiverTheme;
  final String? imageUrl;

  const ReceiverVideoCallUI({
    super.key,
    this.remoteRenderer,
    this.localRenderer,
    required this.callerName,
    required this.duration,
    required this.onEndCall,
    required this.onToggleMic,
    required this.onSwitchCamera,
    required this.onToggleCamera,
    required this.onToggleSpeaker,
    required this.isAudioOn,
    required this.isVideoOn,
    required this.isFrontCameraSelected,
    required this.isSpeakerOn,
    required this.isRemoteVideoOn,
    this.isRemoteCameraOn = true,
    this.isConnected = false,
    this.voiceCall = false,
    this.reconnecting = false,
    this.receiverTheme,
    this.imageUrl,
  });

  @override
  Widget build(BuildContext context) {
    return VideoCallView(
      name: callerName,
      duration: duration,
      palette: CallPalette.receiver(
          brightness: MediaQuery.platformBrightnessOf(context), receiverTheme),
      imageUrl: imageUrl,
      remoteRenderer: remoteRenderer,
      localRenderer: localRenderer,
      isRemoteVideoOn: isRemoteVideoOn,
      isRemoteCameraOn: isRemoteCameraOn,
      isConnected: isConnected,
      voiceCall: voiceCall,
      reconnecting: reconnecting,
      isFrontCameraSelected: isFrontCameraSelected,
      isAudioOn: isAudioOn,
      isVideoOn: isVideoOn,
      isSpeakerOn: isSpeakerOn,
      onToggleMic: onToggleMic,
      onToggleCamera: onToggleCamera,
      onSwitchCamera: onSwitchCamera,
      onToggleSpeaker: onToggleSpeaker,
      onEndCall: onEndCall,
    );
  }
}
