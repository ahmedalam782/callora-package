import 'package:flutter/widgets.dart';

/// iOS only: tells the server whether the app is open (`foreground`) or not
/// (`background`). While the app is in front the socket rings the call, so the
/// server skips the VoIP push; without it iOS shows a fake "Call" banner for a
/// push that has nothing to ring. A locked, backgrounded or closed iPhone is
/// `background` (or silent), so it still gets the VoIP push.
class AppStateReporter with WidgetsBindingObserver {
  AppStateReporter({required this.emit});

  /// Sends a socket event to the server.
  final void Function(String event, dynamic data) emit;

  bool _started = false;

  /// Starts watching the app state. Safe to call on every initialize.
  void start() {
    if (_started) return;
    _started = true;
    WidgetsBinding.instance.addObserver(this);
    send();
  }

  /// Stops reporting (logout): the next user starts it again.
  void stop() {
    if (!_started) return;
    _started = false;
    WidgetsBinding.instance.removeObserver(this);
  }

  /// The current state, sent now. Also called on every (re)connect: a new
  /// socket is a new connection for the server.
  void send() {
    if (!_started) return;
    final resumed =
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    emit('app-state', {'state': resumed ? 'foreground' : 'background'});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Only a fully active app counts as open; inactive (a banner, the app
    // switcher, a call coming in) is not safe to skip the push for.
    emit('app-state', {
      'state': state == AppLifecycleState.resumed ? 'foreground' : 'background',
    });
  }
}
