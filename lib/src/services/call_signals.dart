import '../callora.dart';

/// The messages a call sends to the server, each built in one place so the
/// payload is the same wherever it is sent from.
class CallSignals {
  const CallSignals._();

  /// The server needs all three ids to end a call (`callId` may be empty before
  /// the server has answered `getRoomId`).
  static void endCall({
    required String receiverId,
    required String callerId,
    required String callId,
  }) {
    Callora.socketService.emitMessage('end-call', {
      'receiverId': receiverId,
      'callerId': callerId,
      'callId': callId,
    });
  }

  /// Declines a ringing call; the server needs all three ids.
  static void rejectCall({
    required String callerId,
    required String receiverId,
    required String callId,
  }) {
    Callora.socketService.emitMessage('reject-call', {
      'callerId': callerId,
      'receiverId': receiverId,
      'callId': callId,
    });
  }

  /// Answers a ringing call. Only the first phone to answer wins.
  static void acceptCall(String callId) {
    Callora.socketService.emitMessage('accept-call', {'callId': callId});
  }

  /// Joins the socket room of a call.
  static void joinRoom(String callId) {
    Callora.socketService.emitMessage('joinCallRoom', {'callId': callId});
  }
}
