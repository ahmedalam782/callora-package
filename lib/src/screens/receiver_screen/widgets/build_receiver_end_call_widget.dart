import 'package:material_ui/material_ui.dart';

import '../../../../callora.dart';
import '../../../utils/close_own_route.dart';

class ReceiverEndedCallUI extends StatefulWidget {
  final String callerName;
  final String duration;
  final ReceiverTheme? receiverTheme;
  final CallBranding? branding;
  final String? imageUrl;
  final VoidCallback? onCallAgain;

  const ReceiverEndedCallUI({
    super.key,
    required this.callerName,
    required this.duration,
    this.receiverTheme,
    this.branding,
    this.imageUrl,
    this.onCallAgain,
  });

  @override
  State<ReceiverEndedCallUI> createState() => _ReceiverEndedCallUIState();
}

class _ReceiverEndedCallUIState extends State<ReceiverEndedCallUI> {
  @override
  void dispose() {
    Callora.socketService.offMessage('offer');
    Callora.socketService.offMessage('iceCandidate');
    Callora.socketService.offMessage('callEnded');
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return EndedCallView(
      name: widget.callerName,
      duration: widget.duration,
      palette: CallPalette.receiver(
        brightness: MediaQuery.platformBrightnessOf(context),
        widget.receiverTheme,
        branding: widget.branding,
      ),
      branding: widget.branding,
      imageUrl: widget.callerImageOrUrl,
      onClose: () {
        if (mounted) closeOwnRoute(context);
      },
      onCallAgain: widget.onCallAgain,
    );
  }
}

extension on ReceiverEndedCallUI {
  String? get callerImageOrUrl => imageUrl;
}
