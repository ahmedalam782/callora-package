import 'package:shared_preferences/shared_preferences.dart';

/// Saved branding fields for the background / closed-app ring isolate, where
/// widget builders do not exist.
typedef SavedCallBranding = ({
  String appName,
  String? logoUrl,
  String? logoAsset,
  String? subtitle,
  int? accentColorValue,
});

/// Saves the app name, logo, subtitle and accent colour, so a call that rings
/// while the app is closed can show the real branding.
class CallBrandingStore {
  const CallBrandingStore._();

  static const _appNameKey = 'callora.app_name';
  static const _logoUrlKey = 'callora.logo_url';
  static const _logoAssetKey = 'callora.logo_asset';
  static const _subtitleKey = 'callora.subtitle';
  static const _accentColorKey = 'callora.accent_color';

  /// Saves serializable branding fields so a closed-app ring can show the real
  /// app name and logo URL / asset instead of a hard-coded fallback.
  static Future<void> save({
    String? appName,
    String? logoUrl,
    String? logoAsset,
    String? subtitle,
    int? accentColorValue,
  }) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (appName != null) {
        await _setOrRemove(prefs, _appNameKey, appName);
      }
      // A missing logo or accent removes the old one.
      await _setOrRemove(prefs, _logoUrlKey, logoUrl ?? '');
      await _setOrRemove(prefs, _logoAssetKey, logoAsset ?? '');
      if (subtitle != null) {
        await prefs.setString(_subtitleKey, subtitle);
      } else {
        await prefs.remove(_subtitleKey);
      }
      if (accentColorValue != null) {
        await prefs.setInt(_accentColorKey, accentColorValue);
      } else {
        await prefs.remove(_accentColorKey);
      }
    } catch (_) {}
  }

  /// Reads the saved branding for background / closed-app incoming rings.
  static Future<SavedCallBranding?> load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      final appName = prefs.getString(_appNameKey) ?? '';
      final logoUrl = prefs.getString(_logoUrlKey);
      final logoAsset = prefs.getString(_logoAssetKey);
      final subtitle = prefs.getString(_subtitleKey);
      final accentColorValue = prefs.getInt(_accentColorKey);
      if (appName.isEmpty &&
          (logoUrl == null || logoUrl.isEmpty) &&
          (logoAsset == null || logoAsset.isEmpty) &&
          subtitle == null &&
          accentColorValue == null) {
        return null;
      }
      return (
        appName: appName,
        logoUrl: (logoUrl != null && logoUrl.isNotEmpty) ? logoUrl : null,
        logoAsset:
            (logoAsset != null && logoAsset.isNotEmpty) ? logoAsset : null,
        subtitle: subtitle,
        accentColorValue: accentColorValue,
      );
    } catch (_) {
      return null;
    }
  }

  static Future<void> _setOrRemove(
    SharedPreferences prefs,
    String key,
    String value,
  ) =>
      value.isEmpty ? prefs.remove(key) : prefs.setString(key, value);
}
