import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../call_status.dart';
import '../models/call_branding.dart';
import '../models/call_theme.dart';
import '../widgets/calling_screen.dart';

/// Sends `start-call` and opens the "Calling…" screen. It does not check
/// anything first: [CallPreflight] does that.
class OutgoingCallOpener {
  const OutgoingCallOpener({
    required this.navigatorKey,
    required this.callTheme,
    required this.emit,
  });

  final GlobalKey<NavigatorState>? Function() navigatorKey;
  final CallTheme? Function() callTheme;
  final void Function(String event, dynamic data) emit;

  void open({
    required String receiverId,
    required String callerId,
    required CallType callType,
    required String receiverName,
    String? receiverImage,
    CallBranding? branding,
  }) {
    final wireType = callType.wire;
    emit('start-call', {
      'receiverId': receiverId,
      'callerId': callerId,
      'callType': wireType,
    });

    Widget screen(BuildContext context) => CallScreen(
          callerId: callerId,
          receiverId: receiverId,
          callType: wireType,
          receiverName: receiverName,
          callerTheme: callTheme()?.callerTheme,
          branding: branding,
          receiverImage: receiverImage,
        );

    final key = navigatorKey();
    if (kIsWeb) {
      showDialog(context: key!.currentContext!, builder: screen);
    } else {
      key?.currentState?.push(MaterialPageRoute(builder: screen));
    }
  }
}
