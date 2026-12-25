import 'package:material_ui/material_ui.dart';

import '../models/call_labels.dart';
import 'call_ui/call_colors.dart';

/// Asks the user to allow calls on the lock screen. Returns true for Allow,
/// false for Not now, null when dismissed.
Future<bool?> showLockScreenPrompt(
  BuildContext context, {
  required Color accent,
}) {
  return showDialog<bool>(
    context: context,
    barrierColor: Colors.black.withValues(alpha: 0.55),
    builder: (_) => _LockScreenPrompt(accent: accent),
  );
}

class _LockScreenPrompt extends StatelessWidget {
  const _LockScreenPrompt({required this.accent});

  final Color accent;

  @override
  Widget build(BuildContext context) {
    final labels = CallLabels.current;
    final dark =
        MediaQuery.platformBrightnessOf(context) == Brightness.dark;
    final ground = dark ? CallColors.darkBackground : CallColors.lightBackground;
    final text = dark ? CallColors.darkText : CallColors.lightText;
    final muted = dark ? CallColors.darkMuted : CallColors.lightMuted;
    return Dialog(
      alignment: Alignment.bottomCenter,
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.zero,
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.fromLTRB(
            24, 32, 24, 20 + MediaQuery.paddingOf(context).bottom),
        decoration: BoxDecoration(
          color: ground,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(32)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(shape: BoxShape.circle, color: accent),
              child: const Icon(Icons.call_rounded,
                  color: Colors.white, size: 34),
            ),
            const SizedBox(height: 18),
            Text(
              labels.lockScreenTitle,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: text,
                fontSize: 22,
                fontWeight: FontWeight.w800,
                height: 1.4,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              labels.lockScreenBody,
              textAlign: TextAlign.center,
              style: TextStyle(color: muted, fontSize: 15, height: 1.65),
            ),
            const SizedBox(height: 24),
            Semantics(
              button: true,
              label: labels.allow,
              excludeSemantics: true,
              child: GestureDetector(
                onTap: () => Navigator.pop(context, true),
                behavior: HitTestBehavior.opaque,
                child: Container(
                  height: 56,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: accent,
                    borderRadius: BorderRadius.circular(28),
                  ),
                  child: Text(
                    labels.allow,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 4),
            Semantics(
              button: true,
              label: labels.notNow,
              excludeSemantics: true,
              child: GestureDetector(
                onTap: () => Navigator.pop(context, false),
                behavior: HitTestBehavior.opaque,
                child: SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: Center(
                    child: Text(
                      labels.notNow,
                      style: TextStyle(
                        color: muted,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
