import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// "Reconnecting…" for a call screen.
///
/// The other side's socket dropped (`userDisconnected`): the server ends the
/// call after 10 s unless they return, so [peerAway] is `true` for up to 10 s.
mixin PeerAwayIndicator<T extends StatefulWidget> on State<T> {
  Timer? _peerAwayTimer;

  /// `true` while the other side is away.
  bool peerAway = false;

  bool get isCallEnded;
  bool get isDisposingCall;

  /// Give this to the `userDisconnected` socket listener.
  void handleUserDisconnected(dynamic data) {
    debugPrint('[calling] userDisconnected: $data');
    if (!mounted || isCallEnded || isDisposingCall) return;
    setState(() => peerAway = true);
    _peerAwayTimer?.cancel();
    _peerAwayTimer = Timer(const Duration(seconds: 10), () {
      if (mounted) setState(() => peerAway = false);
    });
  }

  /// Call from `dispose`.
  void disposePeerAway() => _peerAwayTimer?.cancel();
}
