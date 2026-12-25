import 'package:material_ui/material_ui.dart';

import '../widgets/call_ui/call_colors.dart';
import '../widgets/call_photo.dart';

/// App identity shown on the call screens and stored for closed-app rings.
///
/// Pass an instance to `Callora.initialize(branding: ...)` so both the
/// each app supply their own name, header mark and
/// optional accent colour without relying on global static callbacks.
/// Individual call views (`CallHeader`, `IncomingCallView`, `OutgoingCallView`,
/// `ActiveCallView`, `EndedCallView`) also accept an optional [CallBranding]
/// to override [CallBranding.current] on a single screen.
class CallBranding {
  const CallBranding({
    this.appName = '',
    this.subtitle,
    this.logo,
    this.logoAsset,
    this.logoPackage,
    this.logoUrl,
    this.accentColor,
    this.fontFamily,
  });

  /// Display name of the host app (for example `"My App"`). Empty hides
  /// the title line unless `CallLabels.appName` supplies one.
  final String appName;

  /// Small line under [appName] in the header (for example `"مكالمة خاصة"` /
  /// `"Private call"`). When `null`, `CallLabels.privateCall` is used; pass an
  /// empty string `''` to hide the subtitle line altogether.
  final String? subtitle;

  /// Custom widget builder for the header logo mark (and avatar fallback when
  /// no contact photo is available). Cannot be persisted across app restarts,
  /// so also set [logoAsset] or [logoUrl] if the closed-app native ring needs
  /// an image reference.
  final Widget Function(BuildContext context, double size)? logo;

  /// Used when [logo] is not provided, and saved to `CallSessionStore` for
  /// background / closed-app rings.
  final String? logoAsset;

  /// Optional package name when [logoAsset] lives inside a Flutter package.
  final String? logoPackage;

  /// Network URL for the app logo. Used when [logo] and [logoAsset] are not
  /// provided, and saved to `CallSessionStore` for closed-app native rings.
  final String? logoUrl;

  /// Optional brand accent colour (defaults to `#2F5BEA` when neither this nor
  /// `CallTheme` overrides it).
  final Color? accentColor;

  /// Optional font family applied to the call screen typography.
  final String? fontFamily;

  /// Active branding set by `Callora.initialize`.
  static CallBranding current = const CallBranding();

  /// Whether any visual logo source ([logo], [logoAsset] or [logoUrl]) is set.
  bool get hasLogo =>
      logo != null ||
      (logoAsset != null && logoAsset!.isNotEmpty) ||
      (logoUrl != null && logoUrl!.isNotEmpty);

  /// Builds the logo widget at [size]. With no logo configured it draws the
  /// package's built-in call mark (an accent square with a handset), so the header is
  /// never empty and the host app needs no logo file.
  Widget buildLogo(BuildContext context, {double size = 30}) {
    if (logo != null) {
      return SizedBox.square(
        dimension: size,
        child: logo!(context, size),
      );
    }
    final asset = logoAsset;
    if (asset != null && asset.isNotEmpty) {
      return SizedBox.square(
        dimension: size,
        child: Image.asset(
          asset,
          package: logoPackage,
          width: size,
          height: size,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
          errorBuilder: (_, __, ___) => const SizedBox.shrink(),
        ),
      );
    }
    final url = logoUrl;
    if (url != null && url.isNotEmpty) {
      final resolved = CallPhotoCheck.urlResolver?.call(url) ?? url;
      return SizedBox.square(
        dimension: size,
        child: Image.network(
          resolved,
          headers: CallPhotoCheck.headersFor(resolved),
          width: size,
          height: size,
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
          errorBuilder: (_, __, ___) => const SizedBox.shrink(),
        ),
      );
    }
    // No logo given: a plain square in the accent colour with a handset.
    return SizedBox.square(
      dimension: size,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: accentColor ?? CallColors.brandAccent,
          borderRadius: BorderRadius.circular(size * 0.3),
        ),
        child: Icon(Icons.call_rounded, size: size * 0.6, color: Colors.white),
      ),
    );
  }

  CallBranding copyWith({
    String? appName,
    String? subtitle,
    Widget Function(BuildContext context, double size)? logo,
    String? logoAsset,
    String? logoPackage,
    String? logoUrl,
    Color? accentColor,
    String? fontFamily,
  }) {
    return CallBranding(
      appName: appName ?? this.appName,
      subtitle: subtitle ?? this.subtitle,
      logo: logo ?? this.logo,
      logoAsset: logoAsset ?? this.logoAsset,
      logoPackage: logoPackage ?? this.logoPackage,
      logoUrl: logoUrl ?? this.logoUrl,
      accentColor: accentColor ?? this.accentColor,
      fontFamily: fontFamily ?? this.fontFamily,
    );
  }
}
