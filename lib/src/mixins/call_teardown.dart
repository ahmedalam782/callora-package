import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../callora.dart';
import '../call_status.dart';
import '../native_call/native_call.dart';
import '../services/call_signals.dart';
import '../services/peer_session.dart';
import '../services/socket_listener_group.dart';
import '../utils/close_own_route.dart';

/// How a call screen ends: leave the call (tell the server, update the screen,
/// release everything), leave at once after an error, and the clean-up itself.
///
/// The screen gives what it owns (its ids, its [PeerSession], its socket
/// listeners and its timers); the flags [isCallEnded] and [isDisposingCall] live
/// here so every other mixin of the screen sees the same state.
mixin CallTeardown<T extends StatefulWidget> on State<T> {
  /// The call is over: the "call ended" screen shows.
  bool isCallEnded = false;

  /// The screen is closing: late events are ignored.
  bool isDisposingCall = false;

  /// The three ids the server needs to end the call.
  ({String callerId, String receiverId, String callId}) get callIds;

  PeerSession get session;
  SocketListenerGroup get listeners;

  /// Stops every timer of the screen.
  void stopAllTimers();

  /// A forced close also tells the app the call ended (the caller does).
  bool get reportEndedOnImmediateLeave => false;

  void _sendEndCall() {
    final ids = callIds;
    CallSignals.endCall(
      receiverId: ids.receiverId,
      callerId: ids.callerId,
      callId: ids.callId,
    );
  }

  /// Closes the screen straight away (initialisation error or forced close).
  void leaveCallImmediately() {
    debugPrint('[calling] leaveCallImmediately (init error or forced close)');
    if (isCallEnded || isDisposingCall) return;
    isDisposingCall = true;
    isCallEnded = true;
    try {
      _sendEndCall();
      if (reportEndedOnImmediateLeave) {
        Callora.callStatusController.add(CallStatus.ended);
      }
    } catch (_) {}
    stopAllTimers();
    if (mounted) closeOwnRoute(context);
    Future<void>.delayed(const Duration(milliseconds: 400), cleanupCall);
  }

  /// The user ends the call: tell the server, show the ended screen, clean up.
  void leaveCall() async {
    debugPrint(
        '[calling] leaveCall: ${StackTrace.current.toString().split('\n').skip(1).take(3).map((l) => l.trim()).join(' <- ')}');
    if (isCallEnded || isDisposingCall) return;

    isCallEnded = true;
    debugPrint('Leaving call: ${callIds.callId}');

    try {
      _sendEndCall();
      Callora.callStatusController.add(CallStatus.ended);
    } catch (e) {
      debugPrint('Error sending end-call event: $e');
    }

    stopAllTimers();
    if (mounted) setState(() {});
    unawaited(cleanupCall());
  }

  /// Releases everything the call used.
  Future<void> cleanupCall() async {
    final callId = callIds.callId;
    debugPrint('Cleaning up resources for call: $callId');

    try {
      stopAllTimers();
      // Media stream, PeerConnection and renderers
      await session.close();
      listeners.clear();
      CallHandler.endCall(callId);
      CallingKitService.endCall(callId);
      await WakelockPlus.disable();
      debugPrint('Cleanup completed successfully');
    } catch (e) {
      debugPrint('Error during cleanup: $e');
    }
  }
}
