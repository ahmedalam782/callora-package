import 'dart:async';

import '../handle_incoming_call_notification.dart' show CallHandler;

/// iOS only: tells the server this phone's VoIP token, so a locked or closed
/// iPhone can be rung by an APNs VoIP push.
class VoipTokenRegistrar {
  VoipTokenRegistrar({required this.emit});

  /// Sends a socket event to the server.
  final void Function(String event, dynamic data) emit;

  String? _token;
  String? _userId;
  String? _bundleId;

  /// iOS hands the token over a little after launch, so ask until it is
  /// there, then tell the server.
  Future<void> register(String userId) async {
    _userId = userId;
    for (var i = 0; i < 15 && _token == null; i++) {
      _token = await CallHandler.getVoipToken();
      if (_token == null) {
        await Future<void>.delayed(const Duration(seconds: 2));
      }
    }
    await send();
  }

  /// Sent on every (re)connect too: the socket is new each time and the token
  /// must be tied to it.
  Future<void> send() async {
    final token = _token;
    final userId = _userId;
    if (token == null || userId == null) return;
    _bundleId ??= await CallHandler.getBundleId();
    final bundleId = _bundleId;
    emit('register-voip-token', {
      'userId': userId,
      'token': token,
      'platform': 'ios',
      // Which app registered it, so the server uses this app's own topic.
      if (bundleId != null && bundleId.isNotEmpty) ...{
        'bundleId': bundleId,
        'topic': '$bundleId.voip',
      },
    });
  }

  /// Logout: stop VoIP pushes to this phone only (the same account can be
  /// signed in on several phones). Waits a moment so the message leaves.
  /// The last `unregister-voip-token` payload, for a retry over another
  /// connection.
  Map<String, dynamic>? lastUnregister;

  /// Returns false when the socket was down (so the message was not sent).
  Future<bool> unregister({required bool connected}) async {
    final userId = _userId;
    if (userId == null) return true;
    lastUnregister = {
      'userId': userId,
      if (_token != null) 'token': _token,
      'platform': 'ios',
    };
    _userId = null;
    if (!connected) return false;
    emit('unregister-voip-token', lastUnregister);
    await Future<void>.delayed(const Duration(milliseconds: 300));
    return true;
  }
}
