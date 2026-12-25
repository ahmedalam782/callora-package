import 'package:flutter/foundation.dart' show debugPrint;

/// The call screen that is open right now, by call id.
///
/// The native call page (iOS CallKit) has its own End button. When it is
/// pressed, the native side tells Dart, and this finds the open Flutter call
/// screen so it can hang up (tell the server) and close, instead of staying
/// open after the call is over.
class ActiveCall {
  const ActiveCall._();

  static final Map<String, void Function()> _hangUps = {};

  static void register(dynamic callId, void Function() hangUp) {
    if (callId == null || '$callId'.isEmpty) return;
    _hangUps['$callId'] = hangUp;
  }

  static void unregister(dynamic callId, void Function() hangUp) {
    if (_hangUps['$callId'] == hangUp) _hangUps.remove('$callId');
  }

  /// Whether a call screen for [callId] is open right now.
  static bool isOpen(dynamic callId) =>
      callId != null && _hangUps.containsKey('$callId');

  /// Hangs up the open call screen for [callId]. False when none is open.
  static bool hangUp(dynamic callId) {
    if (callId == null) return false;
    final hang = _hangUps['$callId'];
    if (hang == null) return false;
    debugPrint('[calling] ActiveCall.hangUp($callId): native End pressed');
    hang();
    return true;
  }
}
