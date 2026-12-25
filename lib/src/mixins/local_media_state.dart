import 'dart:async';

import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:material_ui/material_ui.dart';

import '../services/call_media_controls.dart';
import '../services/peer_session.dart';
import '../callora.dart';

/// The on / off state of your own microphone, camera and loudspeaker on a call
/// screen, and the four buttons that change it. The media itself belongs to the
/// screen's [PeerSession]; this only flips the flags and the tracks.
mixin LocalMediaState<T extends StatefulWidget> on State<T> {
  bool isAudioOn = true;
  bool isVideoOn = true;
  bool isFrontCameraSelected = true;
  bool isSpeakerOn = false;

  /// The other side's camera is on. When it is off, its avatar shows instead of
  /// a black picture. Set by [handleRemoteCamera].
  bool remoteCameraOn = true;

  /// The two phones are connected (even when the other side sends no video).
  bool peerConnected = false;

  PeerSession get session;
  bool get isDisposingCall;

  /// `true` when the buttons can act: the screen is alive and a stream exists.
  bool get _canToggle =>
      mounted && !isDisposingCall && session.localStream != null;

  void toggleMic() {
    if (!_canToggle) return;
    isAudioOn = !isAudioOn;
    CallMediaControls.setAudioEnabled(session.localStream!, isAudioOn);
    debugPrint('Microphone toggled: $isAudioOn');
    setState(() {});
  }

  bool _openingCamera = false;

  /// In a voice call: the camera is opened the first time it is turned on.
  Future<void> _toggleOptionalCamera() async {
    if (_openingCamera) return;
    _openingCamera = true;
    final on = !isVideoOn;
    final done = await session.setCameraOn(on);
    _openingCamera = false;
    if (!done || !mounted || isDisposingCall) return;
    setState(() => isVideoOn = on);
    // The phone is now held away from the ear.
    if (on && !isSpeakerOn) toggleSpeaker();
  }

  void toggleCamera() {
    if (!_canToggle || !session.cameraAvailable) return;
    if (session.videoUpgrade) {
      _toggleOptionalCamera();
      return;
    }
    isVideoOn = !isVideoOn;
    CallMediaControls.setVideoEnabled(session.localStream!, isVideoOn);
    session.sendCameraState(isVideoOn);
    debugPrint('Camera toggled: $isVideoOn');
    setState(() {});
  }

  /// Call after the media is open: when the camera could not be opened, the
  /// camera shows as off and the other side is told.
  void applyCameraAvailability() {
    if (session.cameraAvailable || !mounted) return;
    setState(() => isVideoOn = false);
    session.sendCameraState(false);
  }

  /// Remembers whether the two phones are connected. Give it the ICE state.
  void trackPeerConnected(RTCIceConnectionState state) {
    _watchNetwork(state);
    final connected =
        state == RTCIceConnectionState.RTCIceConnectionStateConnected ||
            state == RTCIceConnectionState.RTCIceConnectionStateCompleted;
    if (connected != peerConnected && mounted) {
      setState(() => peerConnected = connected);
    }
  }

  /// Give this to the session: the other side turned its camera on or off.
  void handleRemoteCamera(bool on) {
    if (!mounted || isDisposingCall) return;
    setState(() => remoteCameraOn = on);
  }

  Timer? _networkTimer;
  bool _hadPeer = false;

  /// The media stopped arriving: this phone's network may have changed, and
  /// the socket, which the new offer travels on, would not notice for a long
  /// time. A short blip recovers by itself first.
  void _watchNetwork(RTCIceConnectionState state) {
    switch (state) {
      case RTCIceConnectionState.RTCIceConnectionStateConnected:
      case RTCIceConnectionState.RTCIceConnectionStateCompleted:
        _hadPeer = true;
        _networkTimer?.cancel();
        _networkTimer = null;
      case RTCIceConnectionState.RTCIceConnectionStateDisconnected:
      case RTCIceConnectionState.RTCIceConnectionStateFailed:
        if (!_hadPeer) return;
        _networkTimer ??= Timer(const Duration(seconds: 2), () {
          _networkTimer = null;
          if (mounted && !isDisposingCall) Callora.socketService.restart();
        });
      default:
        break;
    }
  }

  /// Front or back camera.
  void switchCamera() {
    if (!_canToggle || (session.videoUpgrade && !isVideoOn)) return;
    isFrontCameraSelected = !isFrontCameraSelected;
    CallMediaControls.switchCamera(session.localStream!);
    debugPrint('Camera switched: front=$isFrontCameraSelected');
    setState(() {});
  }

  void toggleSpeaker() {
    if (!_canToggle) return;
    isSpeakerOn = !isSpeakerOn;
    CallMediaControls.setSpeaker(session.localStream!, isSpeakerOn);
    debugPrint('Speaker toggled: $isSpeakerOn');
    setState(() {});
  }
}
