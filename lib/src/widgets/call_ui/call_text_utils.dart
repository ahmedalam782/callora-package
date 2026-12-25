// Text helpers: reading direction and initials.

import 'package:material_ui/material_ui.dart';

TextDirection directionOf(String text) =>
    RegExp(r'[\u0600-\u06FF]').hasMatch(text)
        ? TextDirection.rtl
        : TextDirection.ltr;

final _letterOrDigit = RegExp(r'[\p{L}\p{N}]', unicode: true);

/// The first letters of the first two words of [name]: "Mona Adel" is "MA".
/// Brackets, quotes and other marks are skipped, so "Omar (test)" is "OT" and
/// a name with no letter at all is "?".
String initialsOf(String name) {
  final letters = name
      .trim()
      .split(RegExp(r'\s+'))
      .map((w) => _letterOrDigit.firstMatch(w)?.group(0))
      .whereType<String>()
      .take(2)
      .map((c) => c.toUpperCase())
      .join();
  return letters.isEmpty ? '?' : letters;
}
