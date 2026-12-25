// Ends or looks up the phone's own (native) call screens.
import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import '../integration/flutter_callkit_incoming.dart';
import 'incoming_dedupe.dart';
import 'call_events.dart';
import 'call_handler.dart';

/// Stops the native ring for [callId]: the looping ringtone, the incoming-call
/// notification and the ring screen. Without this, a call answered or closed
/// in the app keeps ringing, and its notification later turns into a
/// "missed call". Safe to call for a call that is not (or no longer) ringing.
Future<void> endNativeCall(dynamic callId) async {
  if (callId == null || '$callId'.isEmpty) return;
  debugPrint('[calling] endNativeCall($callId) called from: '
      '${StackTrace.current.toString().split('\n').skip(1).take(3).map((l) => l.trim()).join(' <- ')}');
  try {
    if (Platform.isIOS) {
      await CallHandler.endCall('$callId');
    } else {
      await FlutterCallkitIncoming.endCall('$callId');
    }
  } catch (e) {
    debugPrint('endNativeCall failed: $e');
  }
}

/// Native calls the plugin still lists, as maps with at least `id`.
Future<List<Map>> nativeCalls() async {
  try {
    // iOS lists its CallKit calls on the plugin's own channel.
    final calls = Platform.isIOS
        ? await CallHandler.activeCalls()
        : await FlutterCallkitIncoming.activeCalls();
    if (calls is! List) return const [];
    return [
      for (final call in calls)
        if (call is Map) call,
    ];
  } catch (e) {
    debugPrint('activeCalls failed: $e');
    return const [];
  }
}

/// The caller hung up or the call was answered elsewhere. [callId] is the
/// call to stop; when the event does not say which, every call that is still
/// ringing (not answered) is stopped.
Future<void> endRingingNativeCalls([dynamic callId]) async {
  debugPrint('[calling] ending native ring, callId: $callId');
  if (callId != null && '$callId'.isNotEmpty) {
    // Remember it: a late tap on Accept must not open a dead call.
    isDuplicateIncoming('ended', callId);
    await endNativeCall(callId);
    return;
  }
  for (final call in await nativeCalls()) {
    if (call['isAccepted'] == true) continue;
    await endNativeCall(call['id']);
  }
}

/// For a repeat "incoming call" from the server: when the native side already
/// has this call (ringing, or answered on its screen), the in-app ringing
/// screen must stay closed. Returns true when it did. A call that rang while
/// the app was terminated was shown by another isolate, so this isolate's
/// in-memory duplicate check knows nothing about it; the native list is shared.
/// A call answered natively whose accept event was missed is opened here.
Future<bool> nativeCallHandlesIncoming(dynamic callId) async {
  if (callId == null) return false;
  for (final call in await nativeCalls()) {
    if ('${call['id']}' != '$callId') continue;
    if (call['isAccepted'] == true) await openAcceptedNativeCall(call);
    return true;
  }
  return false;
}
