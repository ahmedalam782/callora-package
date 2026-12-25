import 'dart:async';

import 'package:material_ui/material_ui.dart';

/// The running time of a call screen: [callDuration] counts seconds once
/// [startDurationTimer] is called and redraws the screen every second.
mixin CallDurationTimer<T extends StatefulWidget> on State<T> {
  Timer? _durationTimer;

  /// Seconds since the timer started.
  int callDuration = 0;

  /// The call connected once: the screen shows the time, not "Connecting…".
  bool hasConnected = false;

  /// `true` once the screen is closing: the timer then stops by itself.
  bool get isDisposingCall;

  /// Starts counting. The screens call it each time the phones connect; only
  /// the first time counts, so a dropped and restored call keeps its time.
  void startDurationTimer() {
    if (hasConnected) return;
    hasConnected = true;
    callDuration = 0;
    _durationTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (mounted && !isDisposingCall) {
        setState(() => callDuration++);
      } else {
        timer.cancel();
      }
    });
    if (mounted) setState(() {});
    debugPrint('Call timer started');
  }

  void stopDurationTimer() {
    final timer = _durationTimer;
    if (timer != null && timer.isActive) {
      timer.cancel();
      _durationTimer = null;
      debugPrint('Call timer stopped');
    }
  }
}
