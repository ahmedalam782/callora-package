// Your own camera preview: draggable, snaps to a corner.
import 'package:material_ui/material_ui.dart';

import 'video_call_constants.dart';

/// Lets the user drag [child] around the screen; on release it glides to the
/// nearest corner, staying clear of the name at the top and the buttons at the
/// bottom.
class DraggableSelfView extends StatefulWidget {
  const DraggableSelfView({
    super.key,
    required this.child,
    required this.topInset,
    required this.bottomInset,
  });

  final Widget child;
  final double topInset;
  final double bottomInset;

  @override
  State<DraggableSelfView> createState() => DraggableSelfViewState();
}

class DraggableSelfViewState extends State<DraggableSelfView> {
  static const double _margin = 16;

  /// Top-left of the preview; null until the first layout (starts bottom-right).
  Offset? _pos;
  bool _dragging = false;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final minX = _margin;
      final maxX = c.maxWidth - videoSelfWidth - _margin;
      final minY = widget.topInset;
      final maxY = c.maxHeight - videoSelfHeight - widget.bottomInset;
      final pos = _pos ?? Offset(maxX, maxY);
      Offset clamp(Offset o) => Offset(
            o.dx.clamp(minX, maxX < minX ? minX : maxX),
            o.dy.clamp(minY, maxY < minY ? minY : maxY),
          );
      final p = clamp(pos);
      return Stack(
        children: [
          AnimatedPositioned(
            duration:
                _dragging ? Duration.zero : const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            left: p.dx,
            top: p.dy,
            child: GestureDetector(
              onPanStart: (_) => setState(() {
                _dragging = true;
                _pos = p;
              }),
              onPanUpdate: (d) =>
                  setState(() => _pos = clamp((_pos ?? p) + d.delta)),
              onPanEnd: (_) {
                final cur = _pos ?? p;
                final snapX = (cur.dx + videoSelfWidth / 2) < c.maxWidth / 2
                    ? minX
                    : maxX;
                final snapY = (cur.dy + videoSelfHeight / 2) <
                        (minY + maxY + videoSelfHeight) / 2
                    ? minY
                    : maxY;
                setState(() {
                  _dragging = false;
                  _pos = clamp(Offset(snapX, snapY));
                });
              },
              child: widget.child,
            ),
          ),
        ],
      );
    });
  }
}
