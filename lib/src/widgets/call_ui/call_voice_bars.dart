// Bars that move while someone talks.
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../voice_activity.dart';

/// Live voice bars: dance (green when the other person talks, white when you
/// do) and rest as small dots when nobody is talking.
class CallVoiceBars extends StatefulWidget {
  const CallVoiceBars({
    super.key,
    required this.state,
    this.compact = false,
    this.background,
  });

  final VoiceState state;

  /// Small 66x32 pill with five white bars, for the avatar's corner badge.
  final bool compact;

  /// Pill colour in [compact] mode (the app's accent); dark glass otherwise.
  final Color? background;

  @override
  State<CallVoiceBars> createState() => _CallVoiceBarsState();
}

class _CallVoiceBarsState extends State<CallVoiceBars>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void initState() {
    super.initState();
    if (widget.state.anyone) _c.repeat();
  }

  @override
  void didUpdateWidget(CallVoiceBars old) {
    super.didUpdateWidget(old);
    if (widget.state.anyone && !_c.isAnimating) {
      _c.repeat();
    } else if (!widget.state.anyone && _c.isAnimating) {
      _c.stop();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final st = widget.state;
    final compact = widget.compact;
    final color = compact
        ? Colors.white
        : st.them
            ? const Color(0xFF5BD27C)
            : st.you
                ? Colors.white
                : Colors.white.withValues(alpha: 0.4);
    final count = compact ? 5 : 7;
    final barW = compact ? 4.0 : 5.0;
    final gap = compact ? 3.5 : 5.0;
    final rest = compact ? 4.0 : 5.0;
    final minH = compact ? 5.0 : 8.0;
    final amp = compact ? 12.0 : 18.0;
    return Semantics(
      liveRegion: true,
      label: st.them ? 'Speaking' : (st.you ? 'You are speaking' : 'Quiet'),
      child: Container(
        width: compact ? 66 : null,
        height: compact ? 32 : 40,
        alignment: compact ? Alignment.center : null,
        padding: compact ? null : const EdgeInsets.symmetric(horizontal: 18),
        decoration: BoxDecoration(
          color: compact
              ? (widget.background ?? const Color(0xFF2F5BEA))
              : const Color(0x9E1E1A18),
          borderRadius: BorderRadius.circular(compact ? 16 : 20),
        ),
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            return Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                for (var i = 0; i < count; i++) ...[
                  if (i > 0) SizedBox(width: gap),
                  AnimatedContainer(
                    duration: const Duration(milliseconds: 160),
                    width: barW,
                    height: st.anyone
                        ? minH +
                            amp *
                                (0.5 +
                                    0.5 *
                                        math.sin(
                                            _c.value * 2 * math.pi + i * 0.9))
                        : rest,
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}
