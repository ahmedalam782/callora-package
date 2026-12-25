// The call token a push carries must not be written to the device log.
import 'dart:async';

import 'package:callora/src/integration/flutter_callkit_incoming.dart';
import 'package:callora/src/native_call/call_handler.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _secret = 'very-secret-call-token';

/// Everything [body] writes with `print` or `debugPrint`.
Future<String> _logOf(Future<void> Function() body) async {
  final lines = <String>[];
  final original = debugPrint;
  debugPrint = (String? message, {int? wrapWidth}) => lines.add('$message');
  try {
    await runZoned(body,
        zoneSpecification: ZoneSpecification(
            print: (self, parent, zone, line) => lines.add(line)));
  } finally {
    debugPrint = original;
  }
  return lines.join('\n');
}

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('showing a ring does not log the push', () async {
    const native = MethodChannel('flutter_callkit_incoming');
    binding.defaultBinaryMessenger
        .setMockMethodCallHandler(native, (_) async => null);
    addTearDown(() => binding.defaultBinaryMessenger
        .setMockMethodCallHandler(native, null));
    final log = await _logOf(() => CallHandler.showIncomingCall(
        notificationData: {'callId': 'c1', 'callToken': _secret}));
    expect(log, isNot(contains(_secret)));
  });

  test('a native call event is not logged', () async {
    const events = EventChannel('flutter_callkit_incoming_events');
    binding.defaultBinaryMessenger.setMockStreamHandler(
        events,
        MockStreamHandler.inline(
            onListen: (arguments, sink) => sink.success({
                  'event': 'com.alam.callora.ACTION_CALL_DECLINE',
                  'body': {
                    'extra': {'callToken': _secret}
                  },
                })));
    addTearDown(() =>
        binding.defaultBinaryMessenger.setMockStreamHandler(events, null));
    Object? received;
    final log = await _logOf(() async {
      received = await FlutterCallkitIncoming.onEvent.first;
    });
    expect(received, isNotNull);
    expect(log, isNot(contains(_secret)));
  });
}
