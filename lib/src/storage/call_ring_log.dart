import 'package:shared_preferences/shared_preferences.dart';

/// Remembers which calls already rang on this phone (for two minutes).
///
/// Saved to shared preferences because the push handler that shows the ring
/// runs in another isolate than the app that later gets the same call from the
/// socket.
class CallRingLog {
  const CallRingLog._();

  static const _rangKey = 'callora.recent_rang';
  static const _rangWindow = Duration(minutes: 2);

  /// Records that the native ring screen was shown for [callId].
  static Future<void> markRang(dynamic callId) async {
    if (callId == null) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      final now = DateTime.now().millisecondsSinceEpoch;
      final entries = _read(prefs, now)..['$callId'] = now;
      await prefs.setStringList(
        _rangKey,
        [for (final e in entries.entries) '${e.key}|${e.value}'],
      );
    } catch (_) {}
  }

  /// Whether [markRang] was called for [callId] in the last two minutes.
  static Future<bool> wasRecentlyRang(dynamic callId) async {
    if (callId == null) return false;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      final now = DateTime.now().millisecondsSinceEpoch;
      return _read(prefs, now).containsKey('$callId');
    } catch (_) {
      return false;
    }
  }

  static Map<String, int> _read(SharedPreferences prefs, int now) {
    final result = <String, int>{};
    for (final entry in prefs.getStringList(_rangKey) ?? const <String>[]) {
      final split = entry.lastIndexOf('|');
      if (split <= 0) continue;
      final at = int.tryParse(entry.substring(split + 1));
      if (at == null || now - at > _rangWindow.inMilliseconds) continue;
      result[entry.substring(0, split)] = at;
    }
    return result;
  }
}
