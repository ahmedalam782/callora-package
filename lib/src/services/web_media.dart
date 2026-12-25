import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

/// Opens the microphone and, when the computer has one, the camera for the web
/// call.
class WebMedia {
  const WebMedia._();

  /// The local stream, or `null` when the devices cannot be opened (the reason
  /// is reported through [onError]).
  static Future<MediaStream?> openLocalStream({
    required void Function() onError,
  }) async {
    try {
      final hasCamera = await _hasVideoInput();
      final constraints = {
        'audio': true,
        'video': hasCamera ? {'facingMode': 'user'} : false,
      };
      debugPrint('Media constraints: $constraints');
      return await navigator.mediaDevices.getUserMedia(constraints);
    } catch (e) {
      debugPrint('Error accessing media devices: $e');
      onError();
      return null;
    }
  }

  static Future<bool> _hasVideoInput() async {
    try {
      final devices = await navigator.mediaDevices.enumerateDevices();
      final hasCamera = devices.any((device) => device.kind == 'videoinput');
      debugPrint('Has video input: $hasCamera');
      return hasCamera;
    } catch (e) {
      debugPrint('Error enumerating devices: $e');
      return false;
    }
  }
}
