// Status line under the name ("Calling..." with animated dots).
import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../models/call_branding.dart';
import 'call_palette.dart';
import 'call_text_utils.dart';
import 'call_duration_chip.dart';

/// A status line such as `"جارٍ الاتصال…"` or the running duration of the call.
class CallStatusText extends StatefulWidget {
  const CallStatusText(
    this.text, {
    super.key,
    required this.palette,
    this.color,
    this.fontFamily,
    this.animateDots = false,
    this.showConnectedDot = false,
    this.tabular = false,
  });

  final String text;
  final CallPalette palette;
  final Color? color;
  final String? fontFamily;

  /// Appends animated `"..."` dots without shifting text layout.
  final bool animateDots;

  /// Shows the `6×6` connected dot next to an active call timer.
  final bool showConnectedDot;

  /// Equal-width digits so a ticking timer does not wobble.
  final bool tabular;

  @override
  State<CallStatusText> createState() => _CallStatusTextState();
}

class _CallStatusTextState extends State<CallStatusText> {
  Timer? _timer;
  int _dots = 0;

  @override
  void initState() {
    super.initState();
    if (widget.animateDots) {
      _timer = Timer.periodic(const Duration(milliseconds: 450), (_) {
        if (mounted) setState(() => _dots = (_dots + 1) % 4);
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final resolvedColor = widget.color ?? widget.palette.mutedText;
    final style = TextStyle(
      fontFamily: widget.fontFamily ?? CallBranding.current.fontFamily,
      color: resolvedColor,
      fontSize: 16,
      fontWeight: FontWeight.w500,
      height: 1.3,
      fontFeatures:
          widget.tabular ? const [FontFeature.tabularFigures()] : null,
    );

    Widget label;
    if (!widget.animateDots) {
      label = Text(widget.text, style: style, textAlign: TextAlign.center);
    } else {
      final cleanText = widget.text.replaceAll(RegExp(r'(\.\.\.|…)$'), '');
      label = Directionality(
        textDirection: directionOf(cleanText),
        child: Text.rich(
          TextSpan(
            style: style,
            children: [
              TextSpan(text: cleanText),
              TextSpan(text: '.' * _dots),
              TextSpan(
                text: '.' * (3 - _dots),
                style: style.copyWith(color: Colors.transparent),
              ),
            ],
          ),
          textAlign: TextAlign.center,
        ),
      );
    }

    if (!widget.showConnectedDot) return label;

    return CallDurationChip(
      widget.text,
      fontFamily: widget.fontFamily,
      color: resolvedColor,
    );
  }
}
