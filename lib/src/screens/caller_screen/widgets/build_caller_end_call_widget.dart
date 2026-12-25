import 'package:material_ui/material_ui.dart';

import '../../../../callora.dart';
import '../../../utils/close_own_route.dart';

class CallerEndedCallUI extends StatefulWidget {
  final String receiverName;
  final String duration;
  final CallerTheme? callerTheme;
  final CallBranding? branding;
  final String? imageUrl;
  final VoidCallback? onCallAgain;

  const CallerEndedCallUI({
    super.key,
    required this.receiverName,
    required this.duration,
    this.callerTheme,
    this.branding,
    this.imageUrl,
    this.onCallAgain,
  });

  @override
  State<CallerEndedCallUI> createState() => _CallerEndedCallUIState();
}

class _CallerEndedCallUIState extends State<CallerEndedCallUI> {
  @override
  void dispose() {
    Callora.socketService.offMessage('callEnded');
    Callora.socketService.offMessage('answer');
    Callora.socketService.offMessage('iceCandidate');
    Callora.socketService.offMessage('offerAck');
    Callora.socketService.offMessage('answerAck');
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return EndedCallView(
      name: widget.receiverName,
      duration: widget.duration,
      palette: CallPalette.caller(
          brightness: MediaQuery.platformBrightnessOf(context),
          widget.callerTheme,
          branding: widget.branding),
      branding: widget.branding,
      imageUrl: widget.imageUrl,
      onClose: () {
        if (mounted) closeOwnRoute(context);
      },
      onCallAgain: widget.onCallAgain,
    );
  }
}
