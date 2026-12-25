import 'package:material_ui/material_ui.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

import '../../../../callora.dart';
import '../../../widgets/video_call_view.dart';

class CallerVideoCallUI extends StatelessWidget {
  final RTCVideoRenderer? remoteRenderer;
  final RTCVideoRenderer? localRenderer;
  final String receiverName;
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
  final bool connectionFailed;
  final String? errorMessage;
  final VoidCallback onRetry;
  final CallerTheme? callerTheme;
  final String? imageUrl;

  const CallerVideoCallUI({
    super.key,
    this.remoteRenderer,
    this.localRenderer,
    required this.receiverName,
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
    required this.connectionFailed,
    this.errorMessage,
    required this.onRetry,
    this.callerTheme,
    this.imageUrl,
  });

  @override
  Widget build(BuildContext context) {
    return VideoCallView(
      name: receiverName,
      duration: duration,
      palette: CallPalette.caller(
          brightness: MediaQuery.platformBrightnessOf(context), callerTheme),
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
      connectionFailed: connectionFailed,
      errorMessage: errorMessage,
      onRetry: onRetry,
    );
  }
}
