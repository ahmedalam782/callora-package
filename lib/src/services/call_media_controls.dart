import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

/// Small helpers on the local media stream and the video renderers, shared by
/// the caller and the receiver screens. Each helper does one thing and keeps no
/// state: the screen still owns its stream, renderers and on/off flags.
class CallMediaControls {
  const CallMediaControls._();

  /// Turns the microphone on or off without closing the stream.
  static void setAudioEnabled(MediaStream stream, bool enabled) {
    for (final track in stream.getAudioTracks()) {
      track.enabled = enabled;
    }
  }

  /// Turns the camera on or off without closing the stream.
  static void setVideoEnabled(MediaStream stream, bool enabled) {
    for (final track in stream.getVideoTracks()) {
      track.enabled = enabled;
    }
  }

  /// Switches between the front and the back camera.
  static void switchCamera(MediaStream stream) {
    for (final track in stream.getVideoTracks()) {
      // ignore: deprecated_member_use
      track.switchCamera();
    }
  }

  /// Routes the audio to the loudspeaker (`true`) or the earpiece (`false`).
  static void setSpeaker(MediaStream stream, bool on) {
    for (final track in stream.getAudioTracks()) {
      // ignore: deprecated_member_use
      track.enableSpeakerphone(on);
    }
  }

  /// Stops every track and releases the stream. Does nothing for `null`.
  static Future<void> stopStream(MediaStream? stream) async {
    if (stream == null) return;
    for (final track in stream.getTracks()) {
      track.stop();
    }
    await stream.dispose();
  }

  /// Releases a renderer. `dispose()` is asynchronous and can fail when the
  /// Android surface is already gone, so the error is caught on the future.
  static void disposeRenderer(RTCVideoRenderer? renderer, String label) {
    if (renderer == null) return;
    try {
      renderer.srcObject = null;
      renderer.dispose().catchError(
          (Object e) => debugPrint('$label renderer dispose failed: $e'));
    } catch (e) {
      debugPrint('Error disposing $label renderer: $e');
    }
  }
}
