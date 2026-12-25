// The server reported a call as missed while the phone's own ring was showing.
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../integration/flutter_callkit_incoming.dart';
import 'calling_kit_service.dart';
import 'incoming_dedupe.dart';
import 'native_call_actions.dart';

/// The call data of the native rings that a `callMissed` for [callId] leaves
/// unanswered: records still listed and not accepted. [callId] may be null (the
/// event does not say which), meaning every ringing call.
@visibleForTesting
List<Map<String, dynamic>> unansweredRings(List<Map> calls, dynamic callId) {
  final wanted = callId == null ? '' : '$callId';
  return [
    for (final call in calls)
      if (call['isAccepted'] != true &&
          (wanted.isEmpty || '${call['id']}' == wanted) &&
          call['extra'] is Map &&
          (call['extra'] as Map)['callId'] != null)
        Map<String, dynamic>.from(call['extra'] as Map),
  ];
}

/// Stops the native ring of a missed call and shows the missed-call
/// notification (Android).
///
/// Android itself shows that notification only when the ring's own 30 s timer
/// fires. When `callMissed` arrives first, ending the ring cancels that timer,
/// so it is shown here. The record is read before the ring is ended, because
/// ending removes it; if the timer already fired, the record is gone and nothing
/// is shown twice. A call ringing on the in-app screen has no native record and
/// gets no notification.
///
/// The named parameters replace the platform calls in tests.
Future<void> endMissedRing(
  dynamic callId, {
  bool? isAndroid,
  Future<List<Map>> Function() listCalls = nativeCalls,
  Future<void> Function(dynamic callId) endRing = endRingingNativeCalls,
  Future<void> Function(Map<String, dynamic> call) showMissed =
      _showMissedNotification,
  Map<String, dynamic>? inAppCall,
}) async {
  // Before the first await: a late tap on Accept must not open a dead call.
  if (callId != null && '$callId'.isNotEmpty) {
    isDuplicateIncoming('ended', callId);
  }
  final android = isAndroid ?? (!kIsWeb && Platform.isAndroid);
  final missed = android
      ? [...unansweredRings(await listCalls(), callId)]
      : <Map<String, dynamic>>[];
  // The in-app ring has no native record: its own data is the notification's.
  if (android && missed.isEmpty && inAppCall != null) missed.add(inAppCall);
  // Ended first, so the notification sound does not play over the ringtone.
  await endRing(callId);
  for (final call in missed) {
    try {
      debugPrint('[calling] missed-call notification from callMissed: '
          '${call['callId']}');
      await showMissed(call);
    } catch (e) {
      debugPrint('missed-call notification failed: $e');
    }
  }
}

Future<void> _showMissedNotification(Map<String, dynamic> call) async {
  final params = await CallingKitService.buildCallKitParams(call);
  await FlutterCallkitIncoming.showMissCallNotification(params);
}
