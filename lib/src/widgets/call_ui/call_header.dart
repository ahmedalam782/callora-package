// Top line of a call screen: logo and "App name · Voice call".

import 'package:material_ui/material_ui.dart';

import '../../models/call_branding.dart';
import '../../models/call_labels.dart';
import 'call_palette.dart';

/// Top line of the call screens: a small logo (when the app has one) and
/// `"App name · Call type"`, centred.
class CallHeader extends StatelessWidget {
  const CallHeader({
    super.key,
    required this.palette,
    this.branding,
    this.isVideo = false,
  });

  final CallPalette palette;
  final CallBranding? branding;
  final bool isVideo;

  @override
  Widget build(BuildContext context) {
    final labels = CallLabels.current;
    final effectiveBranding = branding ?? CallBranding.current;
    final effectivePalette = palette.withBranding(effectiveBranding);

    final appName = effectiveBranding.appName.isNotEmpty
        ? effectiveBranding.appName
        : labels.appName;
    final subtitle = effectiveBranding.subtitle ??
        (isVideo ? labels.videoCall : labels.voiceCall);
    final text = [appName, subtitle].where((e) => e.isNotEmpty).join(' · ');
    final logo = effectiveBranding.buildLogo(context, size: 24);

    return SizedBox(
      height: 40,
      child: Center(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            logo,
            if (text.isNotEmpty) const SizedBox(width: 8),
            if (text.isNotEmpty)
              Flexible(
                child: Text(
                  text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontFamily: effectiveBranding.fontFamily,
                    color: effectivePalette.text,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
