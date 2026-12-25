// Telling the server this phone's push token (Android).
import 'dart:async';

import 'package:callora/callora.dart';
import 'package:callora/src/services/push_token_registrar.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late List<(String, dynamic)> sent;
  late PushTokenRegistrar push;

  setUp(() {
    sent = [];
    push = PushTokenRegistrar(
      emit: (event, data) => sent.add((event, data)),
      packageName: () async => 'com.example.app',
    );
  });

  const registration = {
    'token': 'fcm-1',
    'platform': 'android',
    'packageName': 'com.example.app',
  };

  test('sends the token with the package name, again on each connection',
      () async {
    await push.start(() async => 'fcm-1');
    await push.send();
    expect(sent.map((s) => s.$1),
        ['register-push-token', 'register-push-token']);
    expect(sent.first.$2, registration);
    expect((sent.first.$2 as Map).containsKey('userId'), isFalse);
  });

  test('without a token nothing is sent', () async {
    await push.start(null);
    await push.start(() async => null);
    await push.start(() async => '');
    await push.start(() async => throw StateError('no Play services'));
    await push.send();
    expect(sent, isEmpty);
  });

  test('a new token replaces the old one', () async {
    await push.start(() async => 'fcm-1');
    sent.clear();
    await push.update('fcm-2');
    await push.update('fcm-2');
    expect(sent.map((s) => (s.$1, (s.$2 as Map)['token'])), [
      ('unregister-push-token', 'fcm-1'),
      ('register-push-token', 'fcm-2'),
    ]);
  });

  test('signing out removes the phone, and offline leaves it to be sent',
      () async {
    await push.start(() async => 'fcm-1');
    sent.clear();
    expect(await push.stop(connected: true), isTrue);
    expect(sent.single.$1, 'unregister-push-token');
    expect(sent.single.$2, {'token': 'fcm-1', 'platform': 'android'});
    await push.send();
    expect(sent, hasLength(1));

    await push.start(() async => 'fcm-1');
    sent.clear();
    expect(await push.stop(connected: false), isFalse);
    expect(sent, isEmpty);
    expect(push.lastRemoval, {'token': 'fcm-1', 'platform': 'android'});
    expect(await push.stop(connected: false), isTrue);
  });

  // The previous user's token must not be registered for the next one.
  test('a token that arrives after sign-out is dropped', () async {
    final slow = Completer<String?>();
    final started = push.start(() => slow.future);
    await push.stop(connected: true);
    slow.complete('late');
    await started;
    await push.send();
    expect(sent, isEmpty);
  });

  test('the socket log never shows a push token', () async {
    final lines = <String>[];
    final original = debugPrint;
    debugPrint = (String? message, {int? wrapWidth}) => lines.add('$message');
    addTearDown(() => debugPrint = original);
    final service = _Connected();
    for (final event in [
      'register-push-token',
      'unregister-push-token',
      'register-voip-token'
    ]) {
      service.emitMessage(event, {'token': 'very-secret-token'});
    }
    service.emitMessage('accept-call', {'callId': 'c1'});
    expect(lines.join('\n'), isNot(contains('very-secret-token')));
    expect(lines.join('\n'), contains('c1'));
  });
}

class _Connected extends SocketService {
  @override
  bool get isConnected => true;
}
