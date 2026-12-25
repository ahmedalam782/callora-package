import 'dart:async';

import 'package:flutter/foundation.dart';

/// Android: tells the server this phone's push (FCM registration) token, so a
/// closed app can be rung. The package does not use Firebase itself: the app
/// gives the token.
class PushTokenRegistrar {
  PushTokenRegistrar({required this.emit, required this.packageName});

  /// Sends a socket event to the server.
  final void Function(String event, dynamic data) emit;

  /// This app's Android package: the server picks the right key with it.
  final Future<String> Function() packageName;

  static const _timeout = Duration(seconds: 10);

  String? _token;

  /// Raised at sign-in and sign-out, so a token still on its way for the
  /// previous user is dropped.
  int _session = 0;

  /// A new signed-in user. [provider] gives the current token, for example
  /// `FirebaseMessaging.instance.getToken`.
  Future<void> start(Future<String?> Function()? provider) async {
    final session = ++_session;
    if (provider == null) return send();
    try {
      final token = await provider().timeout(_timeout);
      if (session != _session || token == null || token.isEmpty) return;
      _token = token;
    } catch (e) {
      // Only the kind of error: a message could carry the token.
      debugPrint('[calling] push token provider failed: ${e.runtimeType}');
      return;
    }
    await send();
  }

  /// Firebase replaced the token (`onTokenRefresh`). The old one is removed.
  Future<void> update(String token) async {
    final old = _token;
    if (token.isEmpty || token == old) return;
    _token = token;
    if (old != null) emit('unregister-push-token', _removal(old));
    await send();
  }

  /// Sent on every (re)connect too: a registration sent while offline is lost.
  Future<void> send() async {
    final token = _token;
    if (token == null) return;
    final session = _session;
    final String name;
    try {
      name = await packageName();
    } catch (e) {
      debugPrint('[calling] package name unavailable: ${e.runtimeType}');
      return;
    }
    if (session != _session || token != _token) return;
    emit('register-push-token', {
      'token': token,
      'platform': 'android',
      'packageName': name,
    });
  }

  /// The last removal, for a retry over another connection.
  Map<String, dynamic>? lastRemoval;

  /// Sign-out: this phone must stop ringing for this user. Returns false when
  /// the socket was down, so the removal still has to be sent.
  Future<bool> stop({required bool connected}) async {
    _session++;
    final token = _token;
    _token = null;
    lastRemoval = token == null ? null : _removal(token);
    if (token == null) return true;
    if (!connected) return false;
    emit('unregister-push-token', lastRemoval);
    // A moment so the message leaves before the socket closes.
    await Future<void>.delayed(const Duration(milliseconds: 300));
    return true;
  }

  static Map<String, dynamic> _removal(String token) =>
      {'token': token, 'platform': 'android'};
}
