import 'dart:async';
import 'package:material_ui/material_ui.dart';

/// A button on a [CallToast]: for example "Open settings".
class CallToastAction {
  const CallToastAction({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;
}

/// A small message on top of the app, shown by the package itself.
class CallToast {
  const CallToast._();

  static OverlayEntry? _entry;
  static Timer? _timer;

  /// Shows [message] at the bottom for 4 seconds, or 9 when it has an [action]
  /// (time to read it and press the button).
  static void show(
    GlobalKey<NavigatorState>? navigatorKey,
    String message, {
    CallToastAction? action,
  }) {
    final overlay = navigatorKey?.currentState?.overlay;
    if (overlay == null || message.isEmpty) return;
    _timer?.cancel();
    _entry?.remove();
    late final OverlayEntry entry;
    void close() {
      _timer?.cancel();
      entry.remove();
      if (_entry == entry) _entry = null;
    }

    entry = OverlayEntry(
      builder: (context) => Positioned(
        left: 16,
        right: 16,
        bottom: MediaQuery.of(context).viewPadding.bottom + 24,
        child: Semantics(
          liveRegion: true,
          child: Material(
            color: const Color(0xFF161D26),
            borderRadius: BorderRadius.circular(20),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    message,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      height: 1.55,
                    ),
                  ),
                  if (action != null) ...[
                    const SizedBox(height: 12),
                    GestureDetector(
                      onTap: () {
                        close();
                        action.onTap();
                      },
                      behavior: HitTestBehavior.opaque,
                      child: Container(
                        height: 44,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(22),
                        ),
                        child: Text(
                          action.label,
                          style: const TextStyle(
                            color: Color(0xFF161D26),
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
    _entry = entry;
    overlay.insert(entry);
    _timer = Timer(Duration(seconds: action == null ? 4 : 9), close);
  }
}
