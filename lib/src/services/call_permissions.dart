import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';

/// Microphone and camera checks that used to live in the host app.
class CallPermissions {
  const CallPermissions._();

  /// Asks for the microphone once, only when it was never asked. A call
  /// answered from the lock screen cannot show a permission prompt.
  static Future<void> askMicrophoneOnce() async {
    if (kIsWeb) return;
    try {
      if (await Permission.microphone.isDenied) {
        await Permission.microphone.request();
      }
    } catch (e) {
      debugPrint('[calling] microphone permission check failed: $e');
    }
  }

  /// Whether the microphone may be used now. Never asks. True when it cannot
  /// be checked, so that another failure is not reported as a refusal.
  static Future<bool> hasMicrophone() async {
    if (kIsWeb) return true;
    try {
      final mic = await Permission.microphone.status;
      return mic.isGranted || mic.isLimited;
    } catch (e) {
      debugPrint('[calling] microphone permission check failed: $e');
      return true;
    }
  }

  /// The microphone must be allowed before a call starts. For a video call the
  /// camera is asked too, but a refusal does not stop the call: it goes on with
  /// sound only (see `PeerSession.cameraAvailable`).
  static Future<bool> ensure({required bool video}) async {
    if (kIsWeb) return true;
    var mic = await Permission.microphone.status;
    if (mic.isDenied) mic = await Permission.microphone.request();
    if (!mic.isGranted && !mic.isLimited) return false;
    if (video) {
      final camera = await Permission.camera.status;
      if (camera.isDenied) await Permission.camera.request();
    }
    return true;
  }
}
