// Flat background of a call screen.

import 'package:flutter/services.dart' show SystemUiOverlayStyle;
import 'package:material_ui/material_ui.dart';

import 'call_palette.dart';

/// Full-screen call background: one flat colour, light or dark. The status bar
/// icons follow it.
class CallBackdrop extends StatelessWidget {
  const CallBackdrop({
    super.key,
    required this.palette,
    required this.child,
    this.imageUrl,
    this.seed,
  });

  final CallPalette palette;
  final Widget child;
  final String? imageUrl;
  final String? seed;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: palette.overlayStyle,
      child: DecoratedBox(
        decoration: BoxDecoration(gradient: palette.background),
        child: SizedBox.expand(child: SafeArea(child: child)),
      ),
    );
  }
}
