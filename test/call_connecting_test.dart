import 'package:callora/src/mixins/call_duration_timer.dart';
import 'package:callora/src/models/call_labels.dart';
import 'package:callora/src/widgets/call_ui/active_call_view.dart';
import 'package:callora/src/widgets/call_ui/call_palette.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _Screen extends StatefulWidget {
  const _Screen();
  @override
  State<_Screen> createState() => _ScreenState();
}

class _ScreenState extends State<_Screen> with CallDurationTimer<_Screen> {
  @override
  bool isDisposingCall = false;

  @override
  Widget build(BuildContext context) => const SizedBox();

  @override
  void dispose() {
    stopDurationTimer();
    super.dispose();
  }
}

void main() {
  testWidgets('a voice call says it is connecting until it connects',
      (tester) async {
    Widget view(bool connecting) => MaterialApp(
          home: ActiveCallView(
            name: 'Ahmed',
            duration: '00:00',
            connecting: connecting,
            palette: CallPalette.caller(null, brightness: Brightness.light),
            isAudioOn: true,
            isSpeakerOn: false,
            onToggleMic: () {},
            onToggleSpeaker: () {},
            onEndCall: () {},
          ),
        );

    await tester.pumpWidget(view(true));
    expect(find.text(CallLabels.current.connecting), findsOneWidget);
    expect(find.text('00:00'), findsNothing);

    await tester.pumpWidget(view(false));
    expect(find.text('00:00'), findsOneWidget);
    expect(find.text(CallLabels.current.connecting), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('a call restored after a drop keeps its time', (tester) async {
    await tester.pumpWidget(const _Screen());
    final screen = tester.state<_ScreenState>(find.byType(_Screen));
    screen.startDurationTimer();
    await tester.pump(const Duration(seconds: 3));
    screen.startDurationTimer();
    await tester.pump(const Duration(seconds: 2));
    expect(screen.callDuration, 5);
    await tester.pumpWidget(const SizedBox());
  });
}
