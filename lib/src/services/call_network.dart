import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';

/// Network checks done before a call starts.
class CallNetwork {
  const CallNetwork._();

  /// Resolves a host, so Wi-Fi that is on but has no internet counts as offline.
  static Future<bool> hasInternet() async {
    if (kIsWeb) return true;
    try {
      final result = await InternetAddress.lookup('google.com')
          .timeout(const Duration(seconds: 4));
      return result.isNotEmpty && result.first.rawAddress.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  /// If the socket dropped, give it a few seconds to reconnect.
  static Future<bool> waitFor(ValueNotifier<bool> connected) async {
    if (connected.value) return true;
    final completer = Completer<bool>();
    void listener() {
      if (connected.value && !completer.isCompleted) completer.complete(true);
    }

    connected.addListener(listener);
    try {
      return await completer.future
          .timeout(const Duration(seconds: 4), onTimeout: () => false);
    } finally {
      connected.removeListener(listener);
    }
  }
}
