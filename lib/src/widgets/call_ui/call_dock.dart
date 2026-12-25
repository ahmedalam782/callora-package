// The panel that holds the call buttons.

import 'package:material_ui/material_ui.dart';

import 'call_palette.dart';

/// A rounded panel holding the call buttons at the bottom of a call screen.
/// With no [palette] it is transparent: the buttons sit straight on the screen.
/// A phone held sideways: little height, so the call screens pack tighter.
bool isShortCallScreen(BuildContext context) =>
    MediaQuery.sizeOf(context).height < 500;

/// The widest the buttons spread, on a tablet or a phone held sideways.
const double callControlsMaxWidth = 440;

class CallDock extends StatelessWidget {
  const CallDock({
    super.key,
    required this.children,
    this.gap = 16,
    this.padding = const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
    this.palette,
    this.expand = false,
  });

  final List<Widget> children;
  final double gap;
  final EdgeInsets padding;

  /// Gives the panel its colour. Leave null for no panel.
  final CallPalette? palette;

  /// Spreads the buttons over the whole width instead of packing them.
  final bool expand;

  @override
  Widget build(BuildContext context) {
    final row = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (var i = 0; i < children.length; i++) ...[
          if (i > 0 && !expand) SizedBox(width: gap),
          if (expand)
            Expanded(child: Center(child: children[i]))
          else
            children[i],
        ],
      ],
    );
    final short = isShortCallScreen(context);
    return Directionality(
      // Phone-style order whatever the app's text direction.
      textDirection: TextDirection.ltr,
      child: Align(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints:
              const BoxConstraints(maxWidth: callControlsMaxWidth + 32),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Container(
              padding: short ? padding.copyWith(top: 8, bottom: 8) : padding,
              decoration: palette == null
                  ? null
                  : BoxDecoration(
                      color: palette!.control,
                      borderRadius: BorderRadius.circular(32),
                    ),
              child: row,
            ),
          ),
        ),
      ),
    );
  }
}
