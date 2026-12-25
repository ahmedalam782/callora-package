// The one place that builds the route to the receiver's call screen.
import 'package:material_ui/material_ui.dart';

import '../models/call_branding.dart';
import '../models/call_theme.dart';
import '../screens/receiver_screen/receiver_screen.dart';

/// The route that opens the call screen of the user who answered.
///
/// Used by both ways of answering: the ring screen inside the app (it replaces
/// itself with this route) and the phone's own Accept button (it pushes this
/// route and removes the ring screen). Only what happens around the route
/// differs, never the screen itself.
MaterialPageRoute<void> receiverCallRoute({
  required String callId,
  required String callType,
  required String receiverId,
  required String callerId,
  required String callerName,
  String? callerImage,
  ReceiverTheme? receiverTheme,
  CallBranding? branding,
}) {
  return MaterialPageRoute<void>(
    builder: (_) => ReceiverScreen(
      callerId: callerId,
      receiverId: receiverId,
      callId: callId,
      callType: callType,
      callerName: callerName,
      receiverTheme: receiverTheme,
      branding: branding,
      callerImage: callerImage,
    ),
  );
}
