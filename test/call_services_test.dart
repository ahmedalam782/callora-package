import 'package:flutter_test/flutter_test.dart';
import 'package:callora/callora.dart';
import 'package:callora/src/services/call_preflight.dart';
import 'package:callora/src/services/call_push_handler.dart';
import 'package:callora/src/services/ice_servers_resolver.dart';

void main() {
  group('CallEndReason', () {
    test('parses the server reasons', () {
      expect(CallEndReason.parse('answered_elsewhere'),
          CallEndReason.answeredElsewhere);
      expect(CallEndReason.parse('not_ringing'), CallEndReason.notRinging);
      expect(CallEndReason.parse('whatever'), CallEndReason.unknown);
    });

    test('dead before connect, except a normal end', () {
      expect(CallEndReason.cancelled.isDeadBeforeConnect, isTrue);
      expect(CallEndReason.ended.isDeadBeforeConnect, isFalse);
      expect(CallEndReason.unknown.isDeadBeforeConnect, isFalse);
    });
  });

  group('CallPayload', () {
    test('is null when the push is not a call', () {
      expect(CallPayload.fromMap({'title': 'hi'}), isNull);
    });

    test('reads the caller image from any known key', () {
      final call = CallPayload.fromMap({'callId': '1', 'callerAvatar': 'u'});
      expect(call!.callerImage, 'u');
      expect(call.toMap()['callerImage'], 'u');
    });

    test('detects an ended push', () {
      expect(CallPayload.isEndedPush({'callStatus': 'call_cancelled'}), isTrue);
      expect(CallPayload.isEndedPush({'callStatus': 'ringing'}), isFalse);
    });
  });

  group('CallPushHandler', () {
    final rung = <Map<String, dynamic>>[];
    final ended = <dynamic>[];
    CallPushHandler handler({bool session = true}) => CallPushHandler(
          hasSession: () async => session,
          showRing: rung.add,
          endRing: (id) async => ended.add(id),
        );
    setUp(() {
      rung.clear();
      ended.clear();
    });

    test('ignores a push that is not a call', () async {
      expect(await handler().handle({'a': 'b'}), isFalse);
      expect(rung, isEmpty);
    });

    test('rings for a new call', () async {
      expect(await handler().handle({'callId': '7'}), isTrue);
      expect(rung.single['callId'], '7');
    });

    test('stops the ring for an ended call', () async {
      await handler().handle({'callId': '7', 'callStatus': 'call_cancelled'});
      expect(ended, ['7']);
      expect(rung, isEmpty);
    });

    test('shows nothing after logout', () async {
      expect(await handler(session: false).handle({'callId': '7'}), isTrue);
      expect(rung, isEmpty);
    });
  });

  group('CallPreflight', () {
    CallPreflight preflight({
      bool permission = true,
      bool internet = true,
      bool socket = true,
    }) =>
        CallPreflight(
          ensurePermissions: ({required bool video}) async => permission,
          hasInternet: () async => internet,
          waitForSocket: () async => socket,
        );

    Future<CallPreflightResult> run(CallPreflight p,
            {String receiver = 'r', String caller = 'c'}) =>
        p.check(receiverId: receiver, callerId: caller, video: false);

    test('ok when everything is there', () async {
      expect(await run(preflight()), CallPreflightResult.ok);
    });

    test('stops on the first missing thing', () async {
      expect(
          await run(preflight(), receiver: ' '), CallPreflightResult.missingId);
      expect(await run(preflight(permission: false, internet: false)),
          CallPreflightResult.permissionDenied);
      expect(await run(preflight(internet: false)),
          CallPreflightResult.noInternet);
      expect(await run(preflight(socket: false)), CallPreflightResult.noSocket);
    });
  });

  group('IceServersResolver', () {
    test('falls back to public STUN with no provider', () async {
      expect(await const IceServersResolver().resolve(),
          IceServersResolver.fallback);
    });

    test('falls back when the provider fails or is empty', () async {
      expect(
          await IceServersResolver(provider: () async => throw 'x').resolve(),
          IceServersResolver.fallback);
      expect(await IceServersResolver(provider: () async => []).resolve(),
          IceServersResolver.fallback);
    });

    test('uses the provider list', () async {
      final list = [
        {'urls': 'turn:t'}
      ];
      expect(
          await IceServersResolver(provider: () async => list).resolve(), list);
    });
  });
}
