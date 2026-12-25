// Remembers which of the two pictures is big: the other person or you.
import 'package:material_ui/material_ui.dart';

/// Holds the "swapped" flag of the video call. By default the other person is
/// full screen and you are in the small box; tapping the small box swaps them,
/// and tapping it again swaps them back.
class VideoSwap extends StatefulWidget {
  const VideoSwap({super.key, required this.builder});

  /// `swapped` is `true` when your own camera is the big picture.
  final Widget Function(
    BuildContext context,
    bool swapped,
    VoidCallback toggle,
  ) builder;

  @override
  State<VideoSwap> createState() => _VideoSwapState();
}

class _VideoSwapState extends State<VideoSwap> {
  bool _swapped = false;

  @override
  Widget build(BuildContext context) {
    return widget.builder(
      context,
      _swapped,
      () => setState(() => _swapped = !_swapped),
    );
  }
}
