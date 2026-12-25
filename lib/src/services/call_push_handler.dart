import '../models/call_payload.dart';

/// Decides what a push does: rings, stops a ring, or is not a call at all.
///
/// The three actions are given in, so this class knows nothing about sockets,
/// notifications or screens and can be tested alone.
class CallPushHandler {
  const CallPushHandler({
    required this.hasSession,
    required this.showRing,
    required this.endRing,
  });

  /// Whether a user is signed in for calls on this device.
  final Future<bool> Function() hasSession;

  /// Rings for a call.
  final void Function(Map<String, dynamic> notificationData) showRing;

  /// Stops the ring of a call.
  final Future<void> Function(dynamic callId) endRing;

  /// Returns `true` when [data] was a call and has been handled. After logout
  /// it is still "handled" but nothing is shown.
  Future<bool> handle(Map<String, dynamic> data) async {
    final call = CallPayload.fromMap(data);
    if (call == null) return false;
    if (!await hasSession()) return true;
    if (CallPayload.isEndedPush(data)) {
      await endRing(call.callId);
      return true;
    }
    showRing(call.toMap());
    return true;
  }
}
