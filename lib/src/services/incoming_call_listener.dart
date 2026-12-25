import 'dart:io';
import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../call_session_store.dart';
import '../call_status.dart';
import '../handle_incoming_call_notification.dart';
import '../native_call/missed_call.dart';
import '../models/call_theme.dart';
import '../socket_service.dart';
import '../utils/call_age.dart';
import '../widgets/receive_calling_screen.dart';

/// Listens to the call events of the server and decides what each one does:
/// ring on the Flutter screen or the native one, stop a ring, or ignore a call
/// that is already over. Everything it needs from the outside is passed in.
class IncomingCallListener {
  IncomingCallListener({
    required this.socket,
    required this.navigatorKey,
    required this.callTheme,
    required this.onStatus,
    required this.isOutgoingCancelled,
    required this.emit,
    this.canShowScreen,
  });

  final SocketService socket;
  final GlobalKey<NavigatorState>? Function() navigatorKey;
  final CallTheme? Function() callTheme;
  final void Function(CallStatus status) onStatus;
  final bool Function() isOutgoingCancelled;
  final void Function(String event, dynamic data) emit;

  /// False while the app is on a page it is about to replace.
  final bool Function()? canShowScreen;

  bool get _canShowScreen => canShowScreen?.call() ?? true;

  /// True while the app is open and in front of the user.
  bool get _appIsInForeground =>
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;

  /// The calls ringing on the in-app screen, by call id: a missed one gets its
  /// missed-call notification from this data (it has no native ring record).
  final Map<String, Map<String, dynamic>> _ringingInApp = {};

  /// Opens the Flutter ring screen for [data]. Returns false when it cannot
  /// (no navigator yet), so the caller can fall back to the native ring.
  bool showRingScreen(dynamic data, {bool skipDuplicateCheck = false}) {
    final navigator = navigatorKey()?.currentState;
    if (navigator == null || !_canShowScreen) return false;
    // Already ringing natively (the same call arrived by push first).
    if (!skipDuplicateCheck && wasIncomingSeen('callkit', data['callId'])) {
      return false; // let the caller fall through to the native path (a no-op)
    }
    if (!skipDuplicateCheck && isDuplicateIncoming('screen', data['callId'])) {
      return true; // already on screen
    }
    if (data is Map && data['callId'] != null) {
      _ringingInApp['${data['callId']}'] = Map<String, dynamic>.from(data);
    }
    navigator.push(
      MaterialPageRoute(
        builder: (_) => ReceiveCallScreen(
          callerId: data['callerId'],
          receiverId: data['receiverId'],
          callId: data['callId'],
          callType: data['callType'],
          callerName: data['callerName'],
          receiverTheme: callTheme()?.receiverTheme,
          callerImage: callerImageFromData(data),
        ),
      ),
    );
    return true;
  }

  /// Set up a listener for incoming calls.
  /// When an 'incomingCall' event arrives via the socket, we handle it by showing a system-level UI.
  void start() {
    // Listen for the 'incomingCall' event from the socket.
    socket.onMessage('incomingCall', (data) {
      debugPrint("Incoming call: $data");
      if (isCallOver(data['callId'])) {
        debugPrint('[calling] ignoring incomingCall for an ended call');
        return;
      }
      if (isStaleCall(data)) return;

      onStatus(CallStatus.incoming);
      // Depending on the platform, we show the incoming call UI differently:
      if (Platform.isIOS) {
        // On iOS, use CallHandler to show the native CallKit incoming call UI.
        if (!isDuplicateIncoming('callkit', data['callId'])) {
          CallHandler.showIncomingCall(notificationData: data);
        }
      } else if (_appIsInForeground && showRingScreen(data)) {
        // The app is open: the call rings on the Flutter call screen itself
        // (same design as everywhere), not as a native banner.
      } else {
        // On Android (and other platforms), use CallingKitService (FlutterCallkitIncoming).
        CallingKitService.showCallkitIncoming(data);
      }

      // After showing the call UI, join the call room on the server.
      emit('joinCallRoom', {'callId': data['callId']});
    });
    // The caller hung up, or the call timed out or was answered elsewhere:
    // stop the native ring. Persistent, because the call screens clear these
    // events with `offMessage` when they close.
    for (final event in const ['callEnded', 'callMissed', 'callRejected']) {
      socket.onPersistentMessage(event, (data) {
        debugPrint('[calling] socket "$event" received: $data');
        if (kIsWeb) return;
        if (event == 'callMissed') {
          // Also leaves a missed-call notification when the ring was native.
          endMissedRing(callIdFromEvent(data),
              inAppCall: _ringingInApp.remove('${callIdFromEvent(data)}'));
        } else {
          _ringingInApp.remove('${callIdFromEvent(data)}');
          endRingingNativeCalls(callIdFromEvent(data));
        }
      });
    }
    // Someone answered a call this phone already cancelled (the server never
    // closed it): tell the server to end it so the answerer is not left
    // connected to nobody. Ignored while an outgoing call is really active.
    socket.onPersistentMessage('callAccepted', (data) {
      if (!isOutgoingCancelled()) return;
      final id = callIdFromEvent(data);
      debugPrint('callAccepted for a cancelled call, ending: $id');
      emit('end-call', {
        'callId': id,
        if (data is Map) 'callerId': data['callerId'],
        if (data is Map) 'receiverId': data['receiverId'],
      });
    });
    // Backend call events the screens do not act on yet, kept in the console.
    for (final event in const ['userDisconnected', 'activeCall']) {
      socket.onPersistentMessage(event, (data) {
        debugPrint('[calling] socket "$event": $data');
      });
    }
    socket.onMessage('UrgentIncomingCall', (data) async {
      debugPrint("Urgent Incoming call: $data");
      // The server can send this while the app is still starting.
      for (var i = 0; i < 30 && !_canShowScreen; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 500));
      }
      if (isCallOver(data['callId'])) return;
      if (isStaleCall(data)) return;
      // The native call screen already rang (or was answered) for this call.
      if (wasIncomingSeen('callkit', data['callId']) ||
          wasIncomingSeen('answered', data['callId'])) {
        return;
      }
      // Rang while the app was terminated: the push handler showed it in
      // another isolate, so the checks above cannot know. Ask the native side.
      if (!kIsWeb && await nativeCallHandlesIncoming(data['callId'])) return;
      // The native ring was shown for this call by the push handler (another
      // isolate), even if its record is already gone, e.g. answered or ended.
      if (!kIsWeb && await CallSessionStore.wasRecentlyRang(data['callId'])) {
        return;
      }
      // An iPhone rings on CallKit here too. The in-app screen could be on top
      // of a late push's CallKit ring, and answering on it left CallKit
      // ringing and the call with no sound. In China there is no CallKit.
      if (!kIsWeb &&
          Platform.isIOS &&
          PlatformDispatcher.instance.locale.countryCode != 'CN') {
        if (isDuplicateIncoming('callkit', data['callId'])) return;
        onStatus(CallStatus.incoming);
        // The native side shows one ring per call id, so a push that comes
        // late does not ring twice.
        CallHandler.showIncomingCall(notificationData: data);
        return;
      }
      if (isDuplicateIncoming('screen', data['callId'])) return;

      onStatus(CallStatus.incoming);
      showRingScreen(data, skipDuplicateCheck: true);

      // After showing the call UI, join the call room on the server.
      // emit('joinCallRoom', {'callId': data['callId']});
    });
    socket.onMessage('getRoomId', (data) {
      debugPrint("getRoomId : $data");
      emit('joinCallRoom', {'callId': data});
    });
  }
}
