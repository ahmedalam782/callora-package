import 'package:flutter/foundation.dart';

import '../callora.dart';

/// The socket listeners one screen registered, so they can all be removed
/// together when the screen closes.
class SocketListenerGroup {
  final List<String> _events = [];

  /// Listens to [event] and remembers it for [clear].
  void on(String event, Function(dynamic) handler) {
    Callora.socketService.onMessage(event, handler);
    _events.add(event);
  }

  /// Removes every listener added with [on].
  void clear() {
    for (final event in _events) {
      try {
        Callora.socketService.offMessage(event);
      } catch (e) {
        debugPrint('Error removing socket listener $event: $e');
      }
    }
    _events.clear();
    debugPrint('Socket listeners cleaned up');
  }
}
