import 'package:flutter_test/flutter_test.dart';
import 'package:callora/src/native_call/incoming_dedupe.dart';
import 'package:callora/src/native_call/missed_call.dart';

Map ring(String id, {bool accepted = false}) => {
      'id': id,
      'isAccepted': accepted,
      'extra': {'callId': id, 'callerName': 'Ahmed', 'callType': 'voice'},
    };

void main() {
  group('unansweredRings', () {
    test('picks the missed call that is still ringing', () {
      final found = unansweredRings([ring('a'), ring('b')], 'b');
      expect(found.map((call) => call['callId']), ['b']);
      expect(found.single['callerName'], 'Ahmed');
    });

    test('skips an answered call and a call that is no longer listed', () {
      expect(unansweredRings([ring('a', accepted: true)], 'a'), isEmpty);
      // The native timeout already fired and removed the record.
      expect(unansweredRings([], 'a'), isEmpty);
    });

    test('without a callId takes every ringing call', () {
      final found =
          unansweredRings([ring('a'), ring('b', accepted: true)], null);
      expect(found.map((call) => call['callId']), ['a']);
    });

    test('skips a record without call data', () {
      expect(
          unansweredRings([
            {'id': 'a'}
          ], 'a'),
          isEmpty);
    });
  });

  group('endMissedRing', () {
    late List<String> steps;
    var listed = <Map>[];

    Future<void> run(String callId,
            {bool isAndroid = true, Map<String, dynamic>? inAppCall}) =>
        endMissedRing(
          callId,
          isAndroid: isAndroid,
          inAppCall: inAppCall,
          listCalls: () async {
            steps.add('list');
            return listed;
          },
          endRing: (id) async {
            steps.add('end $id');
            listed = [];
          },
          showMissed: (call) async => steps.add('show ${call['callId']}'),
        );

    setUp(() => steps = []);

    test('reads the ring, ends it, then shows the notification', () async {
      listed = [ring('m1')];
      await run('m1');
      expect(steps, ['list', 'end m1', 'show m1']);
      expect(wasIncomingSeen('ended', 'm1'), isTrue);
    });

    test('a call that rang on the in-app screen still leaves the notification',
        () async {
      listed = [];
      await run('m9', inAppCall: {'callId': 'm9', 'callerName': 'Sara'});
      expect(steps, ['list', 'end m9', 'show m9']);
    });

    test('the in-app data is not used on top of a native record', () async {
      listed = [ring('m10')];
      await run('m10', inAppCall: {'callId': 'm10'});
      expect(steps, ['list', 'end m10', 'show m10']);
    });

    test('no notification on iOS for an in-app ring', () async {
      await run('m11', isAndroid: false, inAppCall: {'callId': 'm11'});
      expect(steps, ['end m11']);
    });

    test('shows nothing when the native ring is already gone', () async {
      listed = [];
      await run('m2');
      expect(steps, ['list', 'end m2']);
    });

    test('only ends the ring outside Android', () async {
      listed = [ring('m3')];
      await run('m3', isAndroid: false);
      expect(steps, ['end m3']);
    });
  });
}
