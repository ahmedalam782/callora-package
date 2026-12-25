import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'callora_platform_interface.dart';

/// An implementation of [CalloraPlatform] that uses method channels.
class MethodChannelCallora extends CalloraPlatform {
  /// The method channel used to interact with the native platform.
  @visibleForTesting
  final methodChannel = const MethodChannel('callora');

  @override
  Future<String?> getPlatformVersion() async {
    final version =
        await methodChannel.invokeMethod<String>('getPlatformVersion');
    return version;
  }
}
