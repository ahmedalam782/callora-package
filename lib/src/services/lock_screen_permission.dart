import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../call_session_store.dart';
import '../integration/flutter_callkit_incoming.dart'
    show FlutterCallkitIncoming;
import '../widgets/lock_screen_prompt.dart';

/// Android only: explains once why the app wants "display over other apps" and
/// opens that system setting.
class LockScreenPermission {
  const LockScreenPermission._();

  /// Does nothing when already allowed, when the user was asked before, or
  /// when there is no screen to ask on.
  static Future<void> ask(
    GlobalKey<NavigatorState>? navigatorKey, {
    required Color accent,
  }) async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      if (await FlutterCallkitIncoming.canDrawOverlays()) return;
      if (await CallSessionStore.overlayAsked()) return;
      final context = navigatorKey?.currentContext;
      if (context == null || !context.mounted) return;
      final allow = await showLockScreenPrompt(context, accent: accent);
      await CallSessionStore.markOverlayAsked();
      if (allow == true) {
        await FlutterCallkitIncoming.requestOverlayPermission();
      }
    } catch (e) {
      debugPrint('askForLockScreenCalls failed: $e');
    }
  }
}
