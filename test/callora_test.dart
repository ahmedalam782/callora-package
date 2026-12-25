import 'package:flutter_test/flutter_test.dart';
import 'package:callora/callora.dart';
import 'package:callora/callora_platform_interface.dart';
import 'package:callora/callora_method_channel.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

class MockCalloraPlatform
    with MockPlatformInterfaceMixin
    implements CalloraPlatform {
  @override
  Future<String?> getPlatformVersion() => Future.value('42');
}

void main() {
  final CalloraPlatform initialPlatform = CalloraPlatform.instance;

  test('$MethodChannelCallora is the default instance', () {
    expect(initialPlatform, isInstanceOf<MethodChannelCallora>());
  });

  test('getPlatformVersion', () async {
    CalloraPlatformVersion calloraPlugin = CalloraPlatformVersion();
    MockCalloraPlatform fakePlatform = MockCalloraPlatform();
    CalloraPlatform.instance = fakePlatform;

    expect(await calloraPlugin.getPlatformVersion(), '42');
  });
}
