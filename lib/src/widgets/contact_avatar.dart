import 'dart:developer' show log;

import 'package:material_ui/material_ui.dart';

import 'call_photo.dart';
import 'call_ui/call_text_utils.dart' as call_text;

/// Round picture of any contact. Shows the
/// initials of [name] on a grey circle when there is no [imageUrl], when it
/// fails to load, or when the "photo" is really a QR code or barcode.
class ContactAvatar extends StatelessWidget {
  const ContactAvatar({
    super.key,
    required this.name,
    this.imageUrl,
    this.size = 40,
    this.backgroundColor,
    this.textColor,
  });

  /// Full name; the initials come from its first two words.
  final String name;

  /// Full photo URL (already resolved), or null / empty for no photo.
  final String? imageUrl;

  final double size;
  final Color? backgroundColor;
  final Color? textColor;

  /// "Ahmed Majed" -> "AM". Works for Arabic names too.
  static String initialsOf(String name) => call_text.initialsOf(name);

  @override
  Widget build(BuildContext context) {
    final url = imageUrl;
    final logo = CallPhotoCheck.fallbackBuilder;

    // No photo (or it can't be shown): the app's logo as it is, not in a
    // circle; without a logo, the initials on a grey circle.
    Widget placeholder() {
      if (logo != null) {
        return SizedBox(width: size, height: size, child: logo(size));
      }
      return Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: backgroundColor ?? const Color(0xFFE0E0E0),
        ),
        child: Text(
          initialsOf(name),
          style: TextStyle(
            fontSize: size * 0.4,
            fontWeight: FontWeight.w600,
            color: textColor ?? const Color(0x99000000),
          ),
        ),
      );
    }

    if (url == null || url.isEmpty) {
      log('ContactAvatar: no photo url for "$name"');
      return placeholder();
    }
    return FutureBuilder<bool>(
      future: CallPhotoCheck.isUsable(url),
      builder: (context, snap) {
        if (snap.data != true) return placeholder();
        return Container(
          width: size,
          height: size,
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: backgroundColor ?? const Color(0xFFE0E0E0),
          ),
          child: Image.network(
            url,
            headers: CallPhotoCheck.headersFor(url),
            fit: BoxFit.cover,
            // Decode at the circle's size, not the photo's.
            cacheWidth: (size * MediaQuery.devicePixelRatioOf(context)).ceil(),
            errorBuilder: (_, __, ___) => placeholder(),
          ),
        );
      },
    );
  }
}
