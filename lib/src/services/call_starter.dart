import '../call_status.dart';
import '../models/call_branding.dart';
import '../utils/call_log.dart';
import 'call_messages.dart';
import 'call_preflight.dart';
import 'outgoing_call_opener.dart';

/// Starts an outgoing call: check everything first, show the reason when
/// something is missing, and only then send `start-call` and open the screen.
class CallStarter {
  const CallStarter({
    required this.preflight,
    required this.opener,
    required this.reportError,
    required this.language,
    required this.onStarting,
  });

  final CallPreflight preflight;
  final OutgoingCallOpener opener;

  /// Shows a message to the user.
  final void Function(String message) reportError;

  /// The app's current language code, for the messages.
  final String? Function() language;

  /// Runs just before the call starts (the last cancel flag is reset).
  final void Function() onStarting;

  Future<void> start({
    required String receiverId,
    required String callerId,
    required CallType callType,
    required String receiverName,
    String? receiverImage,
    CallBranding? branding,
  }) async {
    callLog('startCall: caller=$callerId receiver=$receiverId '
        'type=${callType.name}');
    final result = await preflight.check(
      receiverId: receiverId,
      callerId: callerId,
      video: callType == CallType.video,
    );
    if (result != CallPreflightResult.ok) {
      callLog('startCall aborted: ${result.name}');
      reportError(_messageFor(result, language()));
      return;
    }
    onStarting();
    opener.open(
      receiverId: receiverId,
      callerId: callerId,
      callType: callType,
      receiverName: receiverName,
      receiverImage: receiverImage,
      branding: branding,
    );
  }

  static String _messageFor(CallPreflightResult result, String? code) =>
      switch (result) {
        CallPreflightResult.permissionDenied =>
          CallMessages.permissionDenied(code),
        CallPreflightResult.noInternet => CallMessages.noInternet(code),
        CallPreflightResult.noSocket => CallMessages.connectionFailed(code),
        _ => CallMessages.callFailed(code),
      };
}
