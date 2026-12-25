import 'package:callora/src/widgets/call_ui/active_call_view.dart';
import 'package:callora/src/widgets/call_ui/call_dock.dart';
import 'package:callora/src/widgets/call_ui/call_palette.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  for (final size in const [Size(740, 360), Size(1180, 820), Size(360, 740)]) {
    testWidgets('the call screen fits ${size.width}x${size.height}',
        (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(MaterialApp(
        home: ActiveCallView(
          name: 'Ahmed Mohamed',
          duration: '00:42',
          palette: CallPalette.caller(null, brightness: Brightness.light),
          isAudioOn: true,
          isSpeakerOn: false,
          onToggleMic: () {},
          onToggleSpeaker: () {},
          onEndCall: () {},
        ),
      ));
      expect(tester.takeException(), isNull);
      // The buttons never stretch across a wide screen.
      expect(tester.getSize(find.byType(CallDock)).width,
          lessThanOrEqualTo(size.width));
      final mute = tester.getCenter(find.byIcon(Icons.mic_rounded));
      final speaker = tester.getCenter(find.byIcon(Icons.volume_up_rounded));
      expect(speaker.dx - mute.dx, lessThan(callControlsMaxWidth));
      await tester.pumpWidget(const SizedBox());
    });
  }
}
