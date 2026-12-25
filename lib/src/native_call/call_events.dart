// Native Accept / Decline events: answers, declines and recovers calls.
import 'receiver_route.dart';
import '../services/call_signals.dart';
import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../callora.dart';
import '../integration/entities/entities.dart';

import '../active_call.dart';
import '../call_session_store.dart';
import '../integration/flutter_callkit_incoming.dart';
import 'incoming_dedupe.dart';
import 'call_event_data.dart';

StreamSubscription<CallEvent?>? _callEventsSubscription;

void setupCallEvents() {
  // One listener only: a second one would accept / decline the call twice.
  _callEventsSubscription?.cancel();
  _callEventsSubscription =
      FlutterCallkitIncoming.onEvent.listen((CallEvent? event) {
    if (event == null) return;
    // debugPrint("event.event : ${event.body}");
    // debugPrint("event.event : ${event.event}");

    final extra = event.body['extra'];
    final callId = extra?['callId'];
    final callerId = extra?['callerId'];
    final receiverId = extra?['receiverId'];
    final callerName = extra?['callerName'];
    final callType = extra?['callType'];

    switch (event.event) {
      case Event.actionCallAccept:
        // Answered on the native screen: the in-app ringing screen for the
        // same call must not open afterwards.
        isDuplicateIncoming('answered', callId);
        Callora.callStatusController.add(CallStatus.accepted);
        if (callId != null &&
            callerId != null &&
            receiverId != null &&
            callerName != null) {
          debugPrint('acceptCallWithSocket');
          final shown = acceptCallWithSocket(
            // calling: calling,
            callId: callId,
            callType: callType,
            callerId: callerId,
            receiverId: receiverId,
            callerName: callerName,
            callerImage: callerImageFromData(extra),
          );
          // Only the isolate that really opened the screen consumes the
          // accepted call; a background isolate must leave it for the app.
          if (shown) FlutterCallkitIncoming.endCall(event.body['id'] ?? callId);
        }
        break;
      case Event.actionCallDecline:
        isDuplicateIncoming('answered', callId);
        if (callId != null && callerId != null && receiverId != null) {
          Callora.callStatusController.add(CallStatus.rejected);
          debugPrint('declineCallWithSocket');
          declineCallWithSocket(
            // calling: calling,
            callId: callId,
            callerId: callerId,
            receiverId: receiverId,
            callToken: extra?['callToken']?.toString(),
          );
        }
        break;
      case Event.actionCallIncoming:
        Callora.callStatusController.add(CallStatus.incoming);
        break;
      default:
        break;
    }
  });
}

Future<void> declineCallWithSocket({
  // required Callora calling,
  required String callId,
  required String receiverId,
  required String callerId,
  String? callToken,
}) async {
  // Over the app's socket: at once, or as soon as it is back. "Connected" can
  // also be the memory of a connection that died while the app slept, so the
  // decline goes over a new, short-lived connection too; the server ignores the
  // second one.
  CallSignals.rejectCall(
      callerId: callerId, receiverId: receiverId, callId: callId);
  final session = await CallSessionStore.load();
  if (session == null) return;
  await SocketService.sendOnce(
    serverUrl: session.serverUrl,
    userId: session.userId,
    // The push's own token when there is one: it works with the app closed.
    // Asking the app for one may hang while it wakes, and the system can put
    // it back to sleep: do not wait long.
    token: callToken ??
        await Callora.socketService
            .currentToken(timeout: const Duration(seconds: 2)) ??
        await CallSessionStore.loadToken(),
    event: 'reject-call',
    data: {
      'callerId': callerId,
      'receiverId': receiverId,
      'callId': callId,
    },
  );
}

/// Accepts a call the user already accepted on the native screen while the
/// app was terminated: that event is sent before Flutter listens and is lost,
/// but the native side still lists the call as accepted.
Future<void> recoverAcceptedCall() async {
  try {
    final calls = await FlutterCallkitIncoming.activeCalls();
    if (calls is! List) return;
    for (final call in calls) {
      if (call is! Map || call['isAccepted'] != true) continue;
      await openAcceptedNativeCall(call);
    }
  } catch (e) {
    debugPrint('recoverAcceptedCall failed: $e');
  }
}

/// Opens the call screen for a native call record that was answered on the
/// native screen, then ends that record so it is not accepted twice.
Future<void> openAcceptedNativeCall(Map call) async {
  final extra = call['extra'];
  if (extra is! Map) return;
  final callId = extra['callId'];
  final callerId = extra['callerId'];
  final receiverId = extra['receiverId'];
  final callerName = extra['callerName'];
  if (callId == null ||
      callerId == null ||
      receiverId == null ||
      callerName == null) {
    return;
  }
  // Answered: the in-app ringing screen must not open for this call.
  isDuplicateIncoming('answered', callId);
  // Already opened (the native accept event, or an earlier recovery): a second
  // call screen would send a second `accept-call`, which the server answers
  // with `callEnded` / `not_ringing` and that ends the real call.
  if (wasIncomingSeen('accept', callId) || ActiveCall.isOpen(callId)) return;
  final shown = acceptCallWithSocket(
    callId: '$callId',
    callType: '${extra['callType'] ?? 'voice'}',
    callerId: '$callerId',
    receiverId: '$receiverId',
    callerName: '$callerName',
    callerImage: callerImageFromData(extra),
  );
  if (shown) await endNativeCall(call['id'] ?? callId);
}

/// Returns whether the call screen was opened (false while there is no
/// navigator, e.g. in the background isolate, or the app cannot show it yet).
bool acceptCallWithSocket({
  // required Callora calling,
  required String callId,
  required String callType,
  required String receiverId,
  required String callerId,
  required String callerName,
  String? callerImage,
}) {
  debugPrint("iam in accept call");

  // The caller already hung up / it timed out: nothing to join. Report it as
  // handled so the native ring record is dismissed.
  if (wasIncomingSeen('ended', callId)) return true;

  // CallSignals.joinRoom(callId);
  // debugPrint("iam in accept call");
  final navigator = Callora.navigatorKey?.currentState;
  if (navigator == null || !Callora.canShowCallScreen) return false;
  // One call screen per call: a repeat accept (native event + recovery, or a
  // re-sent incoming call) must not open a second screen and a second accept.
  if (isDuplicateIncoming('accept', callId) || ActiveCall.isOpen(callId)) {
    debugPrint('[calling] accept for $callId ignored: already open');
    return true;
  }
  // Answered on the notification: the in-app ring screen for this call may
  // still be open underneath. Remove it before opening the call.
  ReceiveCallScreen.dismissAnswered(callId);
  navigator.push(
    receiverCallRoute(
      callerId: callerId,
      receiverId: receiverId,
      callId: callId,
      callType: callType,
      callerName: callerName,
      callerImage: callerImage,
      receiverTheme: Callora.callTheme?.receiverTheme,
    ),
  );
  return true;
}
