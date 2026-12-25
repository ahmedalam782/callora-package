// Shown instead of the video call when the connection failed: Retry and End.
import 'package:material_ui/material_ui.dart';

import '../../models/call_branding.dart';
import '../../models/call_labels.dart';
import '../call_ui.dart';
import 'video_call_constants.dart';

class VideoCallFailedView extends StatelessWidget {
  const VideoCallFailedView({
    super.key,
    required this.name,
    required this.palette,
    required this.onEndCall,
    this.imageUrl,
    this.errorMessage,
    this.onRetry,
  });

  final String name;
  final CallPalette palette;
  final String? imageUrl;
  final String? errorMessage;
  final VoidCallback onEndCall;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final labels = CallLabels.current;
    final fontFamily = CallBranding.current.fontFamily;

    Widget pill(String text, VoidCallback onTap,
        {required Color color, required Color textColor, IconData? icon}) {
      return Semantics(
        button: true,
        label: text,
        excludeSemantics: true,
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: Container(
            height: 56,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(28),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: 22, color: textColor),
                  const SizedBox(width: 10),
                ],
                Flexible(
                  child: Text(
                    text,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontFamily: fontFamily,
                      color: textColor,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return CallBackdrop(
      imageUrl: imageUrl,
      seed: name,
      palette: palette,
      child: Column(
        children: [
          const SizedBox(height: 16),
          CallHeader(palette: palette, isVideo: true),
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      width: 148,
                      height: 148,
                      child: Stack(
                        clipBehavior: Clip.none,
                        alignment: Alignment.center,
                        children: [
                          CallAvatar(
                            name: name,
                            palette: palette,
                            imageUrl: imageUrl,
                            size: 140,
                            showOrbit: false,
                          ),
                          PositionedDirectional(
                            end: -2,
                            bottom: -2,
                            child: _WarningBadge(ring: palette.ground),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 36),
                    Text(
                      labels.connectionError,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontFamily: fontFamily,
                        color: palette.text,
                        fontSize: 30,
                        fontWeight: FontWeight.w800,
                        height: 1.15,
                      ),
                    ),
                    if (errorMessage != null && errorMessage!.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 280),
                        child: Text(
                          errorMessage!,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontFamily: fontFamily,
                            color: palette.mutedText,
                            fontSize: 16,
                            height: 1.6,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (onRetry != null) ...[
                  pill(
                    labels.retry,
                    onRetry!,
                    color: palette.text,
                    textColor: palette.ground,
                    icon: Icons.refresh_rounded,
                  ),
                  const SizedBox(height: 12),
                ],
                pill(
                  labels.end,
                  onEndCall,
                  color: videoEndColor,
                  textColor: Colors.white,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The yellow "!" on the corner of the picture.
class _WarningBadge extends StatelessWidget {
  const _WarningBadge({required this.ring});

  final Color ring;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0xFFF2B43A),
        border: Border.all(color: ring, width: 4),
      ),
      child: const Icon(
        Icons.priority_high_rounded,
        size: 22,
        color: Color(0xFF1C1917),
      ),
    );
  }
}
