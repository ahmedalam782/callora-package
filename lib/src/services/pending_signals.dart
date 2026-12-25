import 'package:flutter/foundation.dart';

/// Holds the offer / answer / ICE messages that arrive before the call screen
/// has finished setting up, and replays them in order once it has.
///
/// Messages that arrive while the replay is running are replayed too, so none
/// is lost between the end of the queue and [ready] turning on.
class PendingSignals {
  bool _ready = false;
  final Map<String, List<Map<String, dynamic>>> _queued = {};

  /// `true` once [markReady] has replayed everything.
  bool get ready => _ready;

  /// Runs [handler] now when ready, otherwise keeps [data] under [kind].
  Future<void> handleOrQueue(
    String kind,
    dynamic data,
    Future<void> Function(Map<String, dynamic> data) handler,
  ) async {
    final map = Map<String, dynamic>.from(data as Map);
    if (_ready) {
      await handler(map);
      return;
    }
    _queued.putIfAbsent(kind, () => []).add(map);
    debugPrint('$kind queued - initialization not complete');
  }

  /// Replays what was queued, kind by kind in the order of [handlers], then
  /// turns [ready] on.
  Future<void> markReady(
    Map<String, Future<void> Function(Map<String, dynamic> data)> handlers,
  ) async {
    var pending = true;
    while (pending) {
      pending = false;
      for (final entry in handlers.entries) {
        final list = _queued[entry.key];
        while (list != null && list.isNotEmpty) {
          pending = true;
          await entry.value(list.removeAt(0));
        }
      }
    }
    _ready = true;
    debugPrint('Pending messages processed');
  }
}
