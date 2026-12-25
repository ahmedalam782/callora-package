import 'dart:async';

import 'package:flutter/foundation.dart';

import '../audio_manger.dart';

/// Plays the ringtone of an incoming call and restarts it every 30 s so it
/// never stops by itself while the screen is open.
///
/// The screen says through [isAllowed] when ringing is still wanted (it is not
/// closing); after that every call to [start] does nothing.
class RingtoneController {
  RingtoneController({required this.isAllowed, AudioManager? audio})
      : _audio = audio ?? AudioManager();

  final bool Function() isAllowed;
  final AudioManager _audio;

  bool _active = false;
  Timer? _restartTimer;

  Future<void> start() async {
    if (_active || !isAllowed()) return;
    try {
      await _audio.playRingtone();
      _active = true;
      _restartTimer = Timer.periodic(const Duration(seconds: 30), (timer) {
        if (isAllowed()) {
          _restart();
        } else {
          timer.cancel();
        }
      });
      debugPrint('Ringtone started successfully');
    } catch (e) {
      debugPrint('Error starting ringtone: $e');
    }
  }

  Future<void> _restart() async {
    try {
      await stop();
      await start();
      debugPrint('Ringtone restarted');
    } catch (e) {
      debugPrint('Error restarting ringtone: $e');
    }
  }

  Future<void> stop() async {
    if (!_active) return;
    try {
      await _audio.stopRingtone();
      _active = false;
      final timer = _restartTimer;
      if (timer != null && timer.isActive) {
        timer.cancel();
        _restartTimer = null;
      }
      debugPrint('Ringtone stopped successfully');
    } catch (e) {
      debugPrint('Error stopping ringtone: $e');
    }
  }
}
