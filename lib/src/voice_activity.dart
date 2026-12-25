import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';

/// Who is making sound on the call right now.
@immutable
class VoiceState {
  const VoiceState({this.you = false, this.them = false});

  /// Your microphone is picking up speech.
  final bool you;

  /// The other person's voice is coming in.
  final bool them;

  bool get anyone => you || them;

  static const silent = VoiceState();

  @override
  bool operator ==(Object other) =>
      other is VoiceState && other.you == you && other.them == them;

  @override
  int get hashCode => Object.hash(you, them);
}

/// Watches the real audio levels of a WebRTC call (from `getStats`) and says
/// whether you and the other person are talking.
///
/// Levels are 0..1; a short hold keeps the indicator steady between words
/// instead of flickering.
class VoiceActivity {
  VoiceActivity({this.threshold = 0.02});

  final double threshold;
  final ValueNotifier<VoiceState> state = ValueNotifier(VoiceState.silent);

  Timer? _timer;
  DateTime _youAt = DateTime.fromMillisecondsSinceEpoch(0);
  DateTime _themAt = DateTime.fromMillisecondsSinceEpoch(0);
  bool _polling = false;

  static const _hold = Duration(milliseconds: 700);

  /// Starts polling. [connection] is read on every tick, so it may be null at
  /// first and appear later.
  void start(RTCPeerConnection? Function() connection) {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(milliseconds: 300), (_) async {
      if (_polling) return;
      final pc = connection();
      if (pc == null) return;
      _polling = true;
      try {
        final reports = await pc.getStats();
        _read(reports);
      } catch (_) {
        // Stats are best effort; the indicator just stays as it is.
      } finally {
        _polling = false;
      }
    });
  }

  void _read(List<StatsReport> reports) {
    var you = 0.0;
    var them = 0.0;
    for (final r in reports) {
      final level = _level(r.values['audioLevel']);
      if (level == null) continue;
      final kind = '${r.values['kind'] ?? r.values['mediaType'] ?? ''}';
      if (kind.isNotEmpty && kind != 'audio') continue;
      final type = r.type;
      final remote = type == 'inbound-rtp' ||
          (type == 'track' && '${r.values['remoteSource']}' == 'true');
      final local = type == 'media-source' ||
          (type == 'track' && '${r.values['remoteSource']}' != 'true');
      if (remote && level > them) them = level;
      if (local && level > you) you = level;
    }
    final now = DateTime.now();
    if (you > threshold) _youAt = now;
    if (them > threshold) _themAt = now;
    final next = VoiceState(
      you: now.difference(_youAt) < _hold,
      them: now.difference(_themAt) < _hold,
    );
    if (next != state.value) state.value = next;
  }

  static double? _level(Object? v) {
    if (v is num) return v.toDouble();
    if (v is String) return double.tryParse(v);
    return null;
  }

  void dispose() {
    _timer?.cancel();
    _timer = null;
    state.dispose();
  }
}
