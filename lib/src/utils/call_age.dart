import 'call_log.dart';

/// A call the server sent again after this phone reconnected (it was in the
/// background, so the "cancelled" event was missed). When the event says when
/// the call started and that is older than the ring time, it already ended.
/// Without a time in the event nothing can be told, and it rings as before.
bool isStaleCall(dynamic data) {
  if (data is! Map) return false;
  for (final key in const [
    'createdAt',
    'startedAt',
    'timestamp',
    'callTime',
    'time',
  ]) {
    final raw = data[key];
    if (raw == null) continue;
    DateTime? at;
    if (raw is num) {
      // Seconds or milliseconds since 1970.
      at = DateTime.fromMillisecondsSinceEpoch(
        raw > 100000000000 ? raw.toInt() : (raw * 1000).toInt(),
      );
    } else {
      at = DateTime.tryParse('$raw');
    }
    if (at == null) continue;
    final age = DateTime.now().difference(at);
    if (age > const Duration(seconds: 40)) {
      callLog('ignoring a call that started ${age.inSeconds}s '
          'ago; it already ended (key: $key)');
      return true;
    }
    return false;
  }
  return false;
}
