import 'package:callora/src/mixins/connection_retry.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:material_ui/material_ui.dart';

class _Screen extends StatefulWidget {
  const _Screen();
  @override
  State<_Screen> createState() => _ScreenState();
}

class _ScreenState extends State<_Screen> with ConnectionRetry<_Screen> {
  int offers = 0;

  @override
  bool isCallEnded = false;
  @override
  bool isDisposingCall = false;
  @override
  bool isRemoteVideoOn = true; // a video call that was already running

  @override
  Future<void> resendOffer() async => offers++;

  @override
  Widget build(BuildContext context) => const SizedBox();

  @override
  void dispose() {
    stopConnectionTimeout();
    stopRetryTimer();
    super.dispose();
  }
}

void main() {
  testWidgets('a lost offer is sent again soon while reconnecting',
      (tester) async {
    await tester.pumpWidget(const _Screen());
    final screen = tester.state<_ScreenState>(find.byType(_Screen));

    screen.handleIceConnectionState(
        RTCIceConnectionState.RTCIceConnectionStateDisconnected);
    await tester.pump(const Duration(seconds: 3));
    expect(screen.offers, 1);
    await tester.pump(const Duration(seconds: 5));
    await tester.pump(const Duration(seconds: 3));
    expect(screen.offers, 2);

    screen.handleIceConnectionState(
        RTCIceConnectionState.RTCIceConnectionStateConnected);
    await tester.pump(const Duration(seconds: 40));
    expect(screen.offers, 2);
    await tester.pumpWidget(const SizedBox());
  });
}
