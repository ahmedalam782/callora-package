// Colours of a call screen, derived from the app accent.

import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:material_ui/material_ui.dart';

import '../../models/call_branding.dart';
import '../../models/call_theme.dart';
import 'call_colors.dart';

/// Colours of the call screens. Without a theme they are plain light or dark
/// (the phone's own setting) with the app's accent; [CallerTheme],
/// [ReceiverTheme] and [CallBranding.accentColor] override them.
class CallPalette {
  const CallPalette({
    required this.background,
    required this.text,
    required this.mutedText,
    required this.glow,
    required this.accentDeep,
    required this.control,
    required this.icon,
    this.isDark = false,
    this.usesDefaultBackground = false,
    this.surface,
  });

  /// The flat colour of the screen itself, for what must look cut out of it
  /// (the idle buttons sit on the [control] panel in this colour). Falls back
  /// to the first colour of [background].
  final Color? surface;

  /// The screen colour, whichever way it was given.
  Color get ground =>
      surface ??
      (background is LinearGradient
          ? (background as LinearGradient).colors.first
          : control);

  final Gradient background;
  final bool usesDefaultBackground;
  final bool isDark;
  final Color text;
  final Color mutedText;

  /// Brand accent colour (used for active controls, status highlights and orbit).
  final Color glow;

  /// Darker shade of [glow] used on primary call buttons and the header title.
  final Color accentDeep;

  /// Idle background of secondary squircle controls and secondary pills.
  final Color control;
  final Color icon;

  bool get usesDefaultCrimson =>
      glow.toARGB32() == CallColors.brandAccent.toARGB32();

  SystemUiOverlayStyle get overlayStyle => isDark
      ? const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
          statusBarBrightness: Brightness.dark,
        )
      : const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.dark,
          statusBarBrightness: Brightness.light,
        );

  static Color _deepen(Color color) {
    if (color.toARGB32() == CallColors.brandAccent.toARGB32()) {
      return CallColors.brandDeep;
    }
    final hsl = HSLColor.fromColor(color);
    return hsl.withLightness((hsl.lightness * 0.78).clamp(0.0, 1.0)).toColor();
  }

  factory CallPalette._build({
    Gradient? gradient,
    Color? backgroundColor,
    Color? text,
    Color? glow,
    Color? control,
    Color? icon,
    Color? brandingAccent,
    Brightness? brightness,
  }) {
    final resolvedGlow = brandingAccent ?? glow ?? CallColors.brandAccent;
    final resolvedDeep = _deepen(resolvedGlow);
    final phoneIsDark =
        (brightness ?? PlatformDispatcher.instance.platformBrightness) ==
            Brightness.dark;
    final base =
        phoneIsDark ? CallColors.darkBackground : CallColors.lightBackground;
    final resolvedBg = gradient ??
        LinearGradient(
            colors: [backgroundColor ?? base, backgroundColor ?? base]);

    final sampleColor = backgroundColor ??
        (gradient is LinearGradient && gradient.colors.isNotEmpty
            ? gradient.colors.first
            : base);
    final dark = sampleColor.computeLuminance() < 0.35;

    final resolvedText =
        text ?? (dark ? CallColors.darkText : CallColors.lightText);
    final resolvedMuted = text == null
        ? (dark ? CallColors.darkMuted : CallColors.lightMuted)
        : resolvedText.withValues(alpha: dark ? 0.68 : 0.65);

    return CallPalette(
      background: resolvedBg,
      text: resolvedText,
      mutedText: resolvedMuted,
      glow: resolvedGlow,
      accentDeep: resolvedDeep,
      control:
          control ?? (dark ? CallColors.darkControl : CallColors.lightControl),
      icon: icon ?? resolvedText,
      isDark: dark,
      usesDefaultBackground: gradient == null && backgroundColor == null,
      surface: sampleColor,
    );
  }

  factory CallPalette.receiver(
    ReceiverTheme? theme, {
    CallBranding? branding,
    Brightness? brightness,
  }) =>
      CallPalette._build(
        gradient: theme?.backgroundGradient,
        backgroundColor: theme?.backgroundColor,
        text: theme?.textColor,
        glow: theme?.glowColor,
        control: theme?.buttonBackgroundColor,
        icon: theme?.iconColor,
        brandingAccent: (branding ?? CallBranding.current).accentColor,
        brightness: brightness,
      );

  factory CallPalette.caller(
    CallerTheme? theme, {
    CallBranding? branding,
    Brightness? brightness,
  }) =>
      CallPalette._build(
        gradient: theme?.backgroundGradient,
        backgroundColor: theme?.backgroundColor,
        text: theme?.textColor,
        glow: theme?.glowColor,
        control: theme?.buttonBackgroundColor,
        icon: theme?.iconColor,
        brandingAccent: (branding ?? CallBranding.current).accentColor,
        brightness: brightness,
      );

  /// The same palette on the dark ground: a video call is always shown on
  /// dark, whatever the phone's setting.
  CallPalette onDark() {
    if (isDark) return this;
    return CallPalette(
      background: const LinearGradient(
        colors: [CallColors.darkBackground, CallColors.darkBackground],
      ),
      text: CallColors.darkText,
      mutedText: CallColors.darkMuted,
      glow: glow,
      accentDeep: accentDeep,
      control: CallColors.darkControl,
      icon: CallColors.darkText,
      isDark: true,
      usesDefaultBackground: usesDefaultBackground,
      surface: CallColors.darkBackground,
    );
  }

  CallPalette withBranding(CallBranding? branding) {
    final accent = branding?.accentColor;
    if (accent == null || accent.toARGB32() == glow.toARGB32()) return this;
    final deep = _deepen(accent);
    return CallPalette(
      background: background,
      text: text,
      mutedText: mutedText,
      glow: accent,
      accentDeep: deep,
      control: control,
      icon: icon,
      isDark: isDark,
      usesDefaultBackground: usesDefaultBackground,
      surface: surface,
    );
  }
}

/// Transparent status bar with white icons, used by dark video overlays.
const SystemUiOverlayStyle callOverlayStyle = SystemUiOverlayStyle(
  statusBarColor: Colors.transparent,
  statusBarIconBrightness: Brightness.light,
  statusBarBrightness: Brightness.dark,
);
