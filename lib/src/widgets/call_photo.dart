import 'dart:async';
import 'dart:developer' show log;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

/// Decides whether a picture is a usable contact photo.
///
/// A profile "photo" that is really a QR code, a barcode or a flat logo looks
/// wrong as an avatar and turns the blurred background into grey mud. Those are
/// almost pure black and white, which a real photo never is, so they are
/// recognised from their pixels and the call screen uses the initials instead.
class CallPhotoCheck {
  const CallPhotoCheck._();

  static final Map<String, Future<bool>> _cache = {};

  /// Headers for loading [url]; set by the host app when its photos sit behind
  /// a login (without them the server refuses and only initials show).
  static Map<String, String>? Function(String url)? headersResolver;

  /// Whether near-black-and-white pictures (QR codes, barcodes, flat logos) are
  /// treated as "not a photo". On by default; an app whose contacts' pictures
  /// really are such images sets this to false to show them as they are.
  static bool rejectCodeImages = true;

  /// Turns a photo path from a call payload into a full URL (a payload may
  /// carry only "uploads/x.png"). Set by the host app; a full URL passes through.
  static String Function(String value)? urlResolver;

  /// Whether the call screens show the contact's photo. On by default: a
  /// contact with a usable picture is shown with it, and anyone else (no
  /// picture, a QR code, a failed load) gets their initials. An app that wants
  /// initials for everyone sets this to false.
  static bool showCallPhotos = true;

  /// The logo for the call screens, which have a dark background; when null
  /// they use [fallbackBuilder].
  static Widget Function(double size)? callLogoBuilder;

  /// What to show when a contact has no usable photo (none, a QR code, or a
  /// failed load), given the circle's size. When null, the initials are shown.
  /// The host app sets this to its logo.
  static Widget Function(double size)? fallbackBuilder;

  /// Headers to send when loading [url], or null for none.
  static Map<String, String>? headersFor(String url) =>
      headersResolver?.call(url);

  static final Map<String, Future<bool>> _strictPortraitCache = {};

  /// True when [url] loads and looks like a photograph. False when it fails to
  /// load, or looks like a QR code or barcode.
  ///
  /// Pass `forceRejectCodes: true` on call-screen portraits so a QR code stored
  /// in a contact's profile image never renders inside the voice orbit, even
  /// when the host app set [rejectCodeImages] to `false` for list avatars.
  static Future<bool> isUsable(String url, {bool forceRejectCodes = false}) =>
      forceRejectCodes
          ? _strictPortraitCache.putIfAbsent(
              url, () => _check(url, forceRejectCodes: true))
          : _cache.putIfAbsent(url, () => _check(url));

  static Future<bool> _check(String url,
      {bool forceRejectCodes = false}) async {
    try {
      final image = await _load(url).timeout(const Duration(seconds: 12));
      final shouldRejectCodes = forceRejectCodes || rejectCodeImages;
      // Loading is all that matters when pictures are shown as they are.
      if (!shouldRejectCodes) return true;
      final data = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      if (data == null) return true;
      final pixels = image.width * image.height;
      if (pixels == 0) return false;

      // About 4000 samples are plenty to tell.
      final step = (pixels / 4000).floor().clamp(1, pixels);
      var total = 0;
      var extreme = 0;
      var dark = 0;
      for (var p = 0; p < pixels; p += step) {
        final i = p * 4;
        final luma = 0.299 * data.getUint8(i) +
            0.587 * data.getUint8(i + 1) +
            0.114 * data.getUint8(i + 2);
        total++;
        if (luma < 45) {
          extreme++;
          dark++;
        } else if (luma > 210) {
          extreme++;
        }
      }
      if (total == 0) return true;
      final extremeShare = extreme / total;
      final darkShare = dark / total;
      // Nearly everything pure black or white, with a real share of both:
      // a QR code or barcode, not a photo.
      final looksLikeCode = shouldRejectCodes &&
          extremeShare > 0.88 &&
          darkShare > 0.2 &&
          darkShare < 0.8;
      if (looksLikeCode) {
        log('CallPhotoCheck: $url rejected as QR/barcode '
            '(extreme=${extremeShare.toStringAsFixed(2)}, '
            'dark=${darkShare.toStringAsFixed(2)})');
      }
      return !looksLikeCode;
    } catch (e) {
      log('CallPhotoCheck: $url failed to load: $e');
      return false;
    }
  }

  static Future<ui.Image> _load(String url) {
    final completer = Completer<ui.Image>();
    // A small copy is enough to judge it (and to see that it loads); decoding
    // a full-size photo here used a lot of memory.
    final stream = ResizeImage(
      NetworkImage(url, headers: headersFor(url)),
      width: 160,
    ).resolve(ImageConfiguration.empty);
    late final ImageStreamListener listener;
    listener = ImageStreamListener(
      (info, _) {
        if (!completer.isCompleted) completer.complete(info.image);
        stream.removeListener(listener);
      },
      onError: (error, stack) {
        if (!completer.isCompleted) completer.completeError(error, stack);
        stream.removeListener(listener);
      },
    );
    stream.addListener(listener);
    return completer.future;
  }
}

/// A dark gradient whose colour comes from [seed] (the contact's name), the
/// way the iPhone gives each contact their own colour. The same name always
/// gets the same colour.
Gradient callGradientFor(String seed) {
  const hues = <double>[212, 262, 330, 172, 28, 142, 350, 195];
  var hash = 0;
  for (final r in seed.runes) {
    hash = (hash * 31 + r) & 0x7fffffff;
  }
  final hue = hues[hash % hues.length];
  return LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [
      HSLColor.fromAHSL(1, hue, 0.42, 0.34).toColor(),
      HSLColor.fromAHSL(1, hue, 0.46, 0.18).toColor(),
      HSLColor.fromAHSL(1, hue, 0.50, 0.08).toColor(),
    ],
    stops: const [0, 0.55, 1],
  );
}
