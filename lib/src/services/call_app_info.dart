import 'dart:async';
import 'dart:ui' show PlatformDispatcher;

import 'package:material_ui/material_ui.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../call_session_store.dart';
import '../models/call_branding.dart';
import '../models/call_labels.dart';

/// What the package knows about the host app: its name, accent colour, font
/// and language. It builds the [CallBranding] of the call screens from them and
/// saves what a call needs while the app is closed.
class CallAppInfo {
  /// The app name. Refreshed from the platform once it is known.
  String name = '';
  Color? accent;
  String? font;

  /// The language code the app gave, used when its `Localizations` are not
  /// available (for example before the first frame).
  String? languageHint;

  /// Takes what the app gave to `initialize`. Values left `null` fall back to
  /// the ones of the full [branding], when there is one.
  void configure({
    String? appName,
    Color? accentColor,
    String? fontFamily,
    CallBranding? branding,
    String? languageCode,
    bool followDevice = false,
  }) {
    languageHint = languageCode;
    this.followDevice = followDevice;
    name = appName ?? branding?.appName ?? '';
    accent = accentColor ?? branding?.accentColor;
    font = fontFamily ?? branding?.fontFamily;
  }

  CallBranding buildBranding() =>
      CallBranding(appName: name, accentColor: accent, fontFamily: font);

  /// True when the app gave no language, labels or role: the package's own
  /// words then follow the language of the phone.
  bool followDevice = false;

  /// The language of the phone (what its settings say), when it is known.
  @visibleForTesting
  static String Function() deviceLanguage =
      () => PlatformDispatcher.instance.locale.languageCode;

  /// The language the app gave. Without one, the language the app shows now
  /// (from its `Localizations`), or with [followDevice] the phone's.
  String? language(GlobalKey<NavigatorState>? navigatorKey) {
    if (followDevice) return deviceLanguage();
    // What the app asked for wins: an Arabic-only app without Arabic
    // `Localizations` reports English there.
    if (languageHint != null) return languageHint;
    final context = navigatorKey?.currentContext;
    if (context != null && context.mounted) {
      try {
        return Localizations.localeOf(context).languageCode;
      } catch (_) {}
    }
    return null;
  }

  /// The branding with the app's real name from the platform, or `null` when
  /// it is already the one in use. The first frame and the saved session are
  /// then never empty.
  Future<CallBranding?> brandingWithPlatformName() async {
    try {
      final platformName = (await PackageInfo.fromPlatform()).appName.trim();
      if (platformName.isNotEmpty && platformName != name) {
        name = platformName;
        return buildBranding();
      }
    } catch (_) {}
    return null;
  }

  /// Saves the ring text and the branding, so a call that rings while the app
  /// is closed shows the same words and logo as the call screens.
  static void saveForClosedApp(CallBranding? branding) {
    unawaited(CallSessionStore.saveRingText(
      contactRole: CallLabels.current.contactRole,
      incomingPrompt: CallLabels.current.incomingPrompt,
    ));
    if (branding != null) {
      final fallbackName = branding.appName.isNotEmpty
          ? branding.appName
          : CallLabels.current.appName;
      unawaited(CallSessionStore.saveBranding(
        appName: fallbackName,
        logoUrl: branding.logoUrl,
        logoAsset: branding.logoAsset,
        subtitle: branding.subtitle,
        accentColorValue: branding.accentColor?.toARGB32(),
      ));
    } else {
      final labelAppName = CallLabels.current.appName;
      if (labelAppName.isNotEmpty) {
        unawaited(CallSessionStore.saveBranding(appName: labelAppName));
      }
    }
  }
}
