import 'package:shared_preferences/shared_preferences.dart';

import 'storage/call_branding_store.dart';
import 'storage/call_ring_log.dart';

export 'storage/call_branding_store.dart' show SavedCallBranding;

/// The socket address, user id, language and branding of the last signed-in
/// session.
///
/// A call can arrive or be declined while the app is not running; the short
/// background handler then has no live widget tree or socket and reads these
/// from shared preferences. The branding and the ring log live in `storage/`;
/// the methods here forward to them so existing callers keep working.
class CallSessionStore {
  const CallSessionStore._();

  static const _urlKey = 'callora.socket_url';
  static const _userKey = 'callora.user_id';
  static const _tokenKey = 'callora.call_token';
  static const _languageKey = 'callora.language';
  static const _contactRoleKey = 'callora.contact_role';
  static const _incomingPromptKey = 'callora.incoming_prompt';
  static const _overlayAskedKey = 'callora.overlay_asked';

  static Future<void> save({
    required String serverUrl,
    required String userId,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      // Another user: the saved token is not theirs.
      final previous = prefs.getString(_userKey);
      if (previous != null && previous != userId) {
        await prefs.remove(_tokenKey);
      }
      await prefs.setString(_urlKey, serverUrl);
      await prefs.setString(_userKey, userId);
    } catch (_) {}
  }

  static Future<({String serverUrl, String userId})?> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      // The background isolate may hold an older copy of the file.
      await prefs.reload();
      final url = prefs.getString(_urlKey);
      final user = prefs.getString(_userKey);
      if (url == null || url.isEmpty || user == null || user.isEmpty) {
        return null;
      }
      return (serverUrl: url, userId: user);
    } catch (_) {
      return null;
    }
  }

  /// Keeps the last call token for the moments the app cannot give one, such
  /// as declining a call while it is closed.
  static Future<void> saveToken(String token) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_tokenKey, token);
    } catch (_) {}
  }

  static Future<String?> loadToken() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      return prefs.getString(_tokenKey);
    } catch (_) {
      return null;
    }
  }

  /// Saves the app's language code. The native ring notification is shown by
  /// the push handler, which runs without the app and cannot ask for it.
  static Future<void> saveLanguage(String code) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_languageKey, code);
    } catch (_) {}
  }

  static Future<String?> loadLanguage() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      return prefs.getString(_languageKey);
    } catch (_) {
      return null;
    }
  }

  /// Saves the two text lines the native incoming-call screen shows besides the
  /// name ("الزبون" and "الزبون يتصل لتنسيق نقطة اللقاء"), so the closed-app
  /// ring matches the Flutter call screen.
  static Future<void> saveRingText({
    String contactRole = '',
    String incomingPrompt = '',
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_contactRoleKey, contactRole);
      await prefs.setString(_incomingPromptKey, incomingPrompt);
    } catch (_) {}
  }

  /// See [CallBrandingStore.save].
  static Future<void> saveBranding({
    String? appName,
    String? logoUrl,
    String? logoAsset,
    String? subtitle,
    int? accentColorValue,
  }) =>
      CallBrandingStore.save(
        appName: appName,
        logoUrl: logoUrl,
        logoAsset: logoAsset,
        subtitle: subtitle,
        accentColorValue: accentColorValue,
      );

  /// See [CallBrandingStore.load].
  static Future<SavedCallBranding?> loadBranding() => CallBrandingStore.load();

  /// Whether the lock-screen permission was already explained to the user.
  static Future<bool> overlayAsked() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_overlayAskedKey) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<void> markOverlayAsked() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_overlayAskedKey, true);
    } catch (_) {}
  }

  /// See [CallRingLog.markRang].
  static Future<void> markRang(dynamic callId) => CallRingLog.markRang(callId);

  /// See [CallRingLog.wasRecentlyRang].
  static Future<bool> wasRecentlyRang(dynamic callId) =>
      CallRingLog.wasRecentlyRang(callId);

  /// Forgets the saved session (logout), so a terminated app can no longer
  /// act on calls for the old user.
  static Future<void> clear() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_urlKey);
      await prefs.remove(_userKey);
      await prefs.remove(_tokenKey);
    } catch (_) {}
  }
}
