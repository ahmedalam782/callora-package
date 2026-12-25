// Default colours of the call screens.

import 'package:material_ui/material_ui.dart';

class CallColors {
  const CallColors._();

  /// The accent when the app sets none (`CallBranding.accentColor`).
  static const Color brandAccent = Color(0xFF2F5BEA);
  static const Color brandDeep = Color(0xFF1E3FB0);

  // Light and dark grounds, chosen with the phone's own setting.
  static const Color lightBackground = Color(0xFFF7F8FA);
  static const Color lightControl = Color(0xFFE7EAF0);
  static const Color lightText = Color(0xFF121821);
  static const Color lightMuted = Color(0xFF4C5768);
  static const Color darkBackground = Color(0xFF10151C);
  static const Color darkControl = Color(0xFF222B37);
  static const Color darkText = Color(0xFFF3F5F8);
  static const Color darkMuted = Color(0xFFA8B3C2);

  // Meaning, not brand: answer, hang up, and something to look at.
  static const Color answerGreen = Color(0xFF137A4B);
  static const Color declineRed = Color(0xFFC62F35);
  static const Color warning = Color(0xFFF2B43A);

  // Kept for apps that read them.
  static const Color primaryText = lightText;
  static const Color mutedText = lightMuted;
  static const Color controlFill = lightControl;
}
