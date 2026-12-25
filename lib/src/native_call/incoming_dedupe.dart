// Remembers calls already handled, so one call never rings twice.

final Map<String, DateTime> _recentIncoming = {};

/// True when this [kind] + [callId] was already handled in the last 2 min.
/// A call can reach the phone twice (socket and push), and must show once.
bool isDuplicateIncoming(String kind, dynamic callId) {
  if (callId == null) return false;
  _forgetOldIncoming();
  final key = '$kind:$callId';
  if (_recentIncoming.containsKey(key)) return true;
  _recentIncoming[key] = DateTime.now();
  return false;
}

/// Whether this [kind] + [callId] was seen, without marking it.
bool wasIncomingSeen(String kind, dynamic callId) {
  if (callId == null) return false;
  _forgetOldIncoming();
  return _recentIncoming.containsKey('$kind:$callId');
}

void _forgetOldIncoming() {
  final now = DateTime.now();
  _recentIncoming
      .removeWhere((_, at) => now.difference(at) > const Duration(minutes: 2));
}

/// Cancelled / missed, or already answered: must not ring again.
bool isCallOver(dynamic callId) =>
    wasIncomingSeen('ended', callId) || wasIncomingSeen('answered', callId);
