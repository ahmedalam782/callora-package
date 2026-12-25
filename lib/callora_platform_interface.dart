import 'package:plugin_platform_interface/plugin_platform_interface.dart';

import 'callora_method_channel.dart';

abstract class CalloraPlatform extends PlatformInterface {
  /// Constructs a CalloraPlatform.
  CalloraPlatform() : super(token: _token);

  static final Object _token = Object();

  static CalloraPlatform _instance = MethodChannelCallora();

  /// The default instance of [CalloraPlatform] to use.
  ///
  /// Defaults to [MethodChannelCallora].
  static CalloraPlatform get instance => _instance;

  /// Platform-specific implementations should set this with their own
  /// platform-specific class that extends [CalloraPlatform] when
  /// they register themselves.
  static set instance(CalloraPlatform instance) {
    PlatformInterface.verifyToken(instance, _token);
    _instance = instance;
  }

  Future<String?> getPlatformVersion() {
    throw UnimplementedError('platformVersion() has not been implemented.');
  }
}
