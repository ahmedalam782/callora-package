// iOS CallKit bridge: ring, end, VoIP token.
import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../../callora.dart';

import '../active_call.dart';
import '../call_session_store.dart';
import 'early_answer.dart';
import 'incoming_dedupe.dart';
import 'call_event_data.dart';
import 'call_events.dart';

class CallHandler {
  static final MethodChannel _channel = MethodChannel(
      Platform.isIOS ? 'com.alam.callora/call' : 'flutter_callkit_incoming');

  static Future<void> showIncomingCall(
      {required Map<String, dynamic> notificationData}) async {
    // May run without the app (push while terminated): use saved language and branding.
    final savedLanguage = await CallSessionStore.loadLanguage();
    final savedBranding = await CallSessionStore.loadBranding();
    final activeBranding = CallBranding.current;
    final resolvedAppName =
        (savedBranding != null && savedBranding.appName.isNotEmpty)
            ? savedBranding.appName
            : (activeBranding.appName.isNotEmpty
                ? activeBranding.appName
                : CallLabels.current.appName);
    final labels = savedLanguage == null
        ? CallLabels.current.withAppName(
            CallLabels.current.appName.isNotEmpty
                ? CallLabels.current.appName
                : resolvedAppName,
          )
        : CallLabels.forLanguage(savedLanguage, appName: resolvedAppName);
    final resolvedLogoUrl =
        savedBranding?.logoUrl ?? activeBranding.logoUrl ?? '';
    final resolvedLogoAsset =
        savedBranding?.logoAsset ?? activeBranding.logoAsset ?? '';
    try {
      await _channel.invokeMethod('showIncomingCall', {
        'callUUID': notificationData['callId'],
        'callId': notificationData['callId'],
        'callerId': notificationData['callerId'],
        'receiverId': notificationData['receiverId'],
        'callerName': notificationData['callerName'] ?? labels.unknownCaller,
        'callerHandle': labels.incomingCall,
        'appName': labels.appName,
        'logoUrl': resolvedLogoUrl,
        'logoAsset': resolvedLogoAsset,
        'callType': notificationData['callType'] ?? "voice",
        'isVideo': notificationData['callType'] == 'video',
        // Kept natively so the in-app call screen can show the photo after
        // the call is answered on the system call page.
        'callerImage': callerImageFromData(notificationData) ?? '',
      });
    } on PlatformException catch (e) {
      debugPrint("Failed to show incoming call: '${e.message}'.");
    }
  }

  /// The iPhone's VoIP (PushKit) push token, or null until iOS has handed it
  /// over. The server needs it to ring a locked or terminated iPhone.
  /// Bundle id of this app (iOS): the VoIP token only works with the APNs
  /// topic `<bundle id>.voip` of the app that registered it.
  static Future<String?> getBundleId() async {
    try {
      return await _channel.invokeMethod<String>('getBundleId');
    } catch (e) {
      debugPrint('getBundleId failed: $e');
      return null;
    }
  }

  static Future<String?> getVoipToken() async {
    try {
      final token = await _channel.invokeMethod<String>('getVoipToken');
      return (token == null || token.isEmpty) ? null : token;
    } catch (e) {
      debugPrint('getVoipToken failed: $e');
      return null;
    }
  }

  /// Calls CallKit still has (iOS only): maps with `id`, `isAccepted`, `extra`.
  static Future<List<dynamic>> activeCalls() async {
    try {
      return await _channel.invokeMethod<List<dynamic>>('activeCalls') ??
          const [];
    } on PlatformException catch (e) {
      debugPrint("Failed to list calls: '${e.message}'.");
      return const [];
    }
  }

  static Future<void> endCall(String callUUID) async {
    try {
      await _channel.invokeMethod('endCall', {
        'callUUID': callUUID,
      });
    } on PlatformException catch (e) {
      debugPrint("Failed to end call: '${e.message}'.");
    }
  }

  static void initialize() {
    _channel.setMethodCallHandler((call) async {
      // debugPrint(call.method);
      // debugPrint(call.arguments.toString());
      // The End button of the native call page was pressed while the in-app
      // call screen is open: hang up and close it, do not "reject".
      if ((call.method == "callRejected" || call.method == "callEnded") &&
          call.arguments is Map &&
          ActiveCall.hangUp(call.arguments['callId'])) {
        debugPrint('Native End pressed: hanging up the open call screen');
        return;
      }
      // A VoIP push said the call was cancelled after it was answered on the
      // CallKit page: close the call screen, or keep it for the screen that
      // is not built yet (the app is still in the background).
      if (call.method == "callEndedRemotely" && call.arguments is Map) {
        final callId = '${call.arguments['callId']}';
        isDuplicateIncoming('ended', callId);
        ActiveCall.hangUp(callId);
        await EarlyAnswer.markEnded(callId);
        return;
      }
      // End pressed on the native call page after answering, before the call
      // screen exists: tell the server, or the other phone keeps ringing.
      if ((call.method == "callEnded" || call.method == "callRejected") &&
          call.arguments is Map &&
          EarlyAnswer.wasSent('${call.arguments['callId']}') &&
          !ActiveCall.isOpen(call.arguments['callId'])) {
        await EarlyAnswer.endByUser(
          '${call.arguments['callId']}',
          callerId: '${call.arguments['callerId']}',
          receiverId: '${call.arguments['receiverId']}',
        );
        return;
      }
      if (call.method == "callAccepted") {
        debugPrint(
            "Call accepted in Flutter with UUID: ${call.arguments["callUUID"]}");
        _openAcceptedCall(Map<String, dynamic>.from(call.arguments as Map));
      } else if (call.method == "callRejected") {
        debugPrint(
            "Call rejected in Flutter with UUID: ${call.arguments["callUUID"]}");
        declineCallWithSocket(
          callId: call.arguments['callId'],
          callerId: call.arguments['callerId'],
          receiverId: call.arguments['receiverId'],
        );
      } else if (call.method == "callEnded") {
        debugPrint(
            "Call ended in Flutter with UUID: ${call.arguments["callUUID"]}");
        endCall(call.arguments["callUUID"]);
      }
      return;
    });
    // Tell iOS Dart is listening: a call answered while the app was terminated
    // is held natively until now.
    if (Platform.isIOS) {
      _channel.invokeMethod('ready').catchError((e) {
        debugPrint('CallHandler ready failed: $e');
      });
    }
  }

  /// After a cold start the call screen cannot open yet (the app is still
  /// loading), and in the background it cannot be built at all: keep trying
  /// until the call is over. Only time with the app in front counts: if the
  /// screen still does not open after 30 s of that, the call is declined.
  ///
  /// `accept-call` is sent here ([EarlyAnswer]) and the call screen skips it:
  /// a second one makes the server answer `not_ringing` and end the real call.
  static Future<void> _openAcceptedCall(Map<String, dynamic> args) async {
    final callId = args['callId'];
    if (callId == null || '$callId'.isEmpty) return;
    isDuplicateIncoming('answered', callId);
    // The app may be in the background (no frames, so no call screen yet):
    // answer now and keep the caller's offer for the screen.
    if (!wasIncomingSeen('ended', callId)) {
      EarlyAnswer.begin('$callId',
          voice: '${args['callType'] ?? 'voice'}' != 'video',
          upgrade: '${args['callType']}' == 'voice_video');
    }
    var triesInFront = 0;
    while (triesInFront < 60) {
      // Over before there was a screen: there is nothing left to show.
      if (wasIncomingSeen('ended', callId) || EarlyAnswer.isOver('$callId')) {
        EarlyAnswer.discard('$callId');
        await endNativeCall('$callId');
        return;
      }
      final shown = acceptCallWithSocket(
        callId: '$callId',
        callType: '${args['callType'] ?? 'voice'}',
        receiverId: '${args['receiverId']}',
        callerId: '${args['callerId']}',
        callerName: '${args['callerName']}',
        callerImage: callerImageFromData(args),
      );
      if (shown) return;
      await Future<void>.delayed(const Duration(milliseconds: 500));
      if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed) {
        triesInFront++;
      }
    }
    debugPrint('[calling] call screen never opened for $callId: declining');
    EarlyAnswer.discard('$callId');
    await endNativeCall('$callId');
    await declineCallWithSocket(
      callId: '$callId',
      callerId: '${args['callerId']}',
      receiverId: '${args['receiverId']}',
    );
  }
}
