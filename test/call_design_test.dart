import 'dart:math' as math;

import 'package:callora/callora.dart';
import 'package:callora/src/widgets/call_ui/avatar_photo.dart';
import 'package:callora/src/widgets/call_ui/call_colors.dart';
import 'package:callora/src/widgets/call_ui/call_text_utils.dart';
import 'package:callora/src/services/call_toast.dart';
import 'package:callora/src/widgets/lock_screen_prompt.dart';
import 'package:callora/src/widgets/video_call_view.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// WCAG contrast ratio between two colours.
double _contrast(Color a, Color b) {
  final hi = math.max(a.computeLuminance(), b.computeLuminance());
  final lo = math.min(a.computeLuminance(), b.computeLuminance());
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    CallBranding.current = const CallBranding();
    CallLabels.provider = () => const CallLabels();
  });

  group('default colours', () {
    for (final brightness in Brightness.values) {
      test('text and buttons are readable on ${brightness.name}', () {
        final p = CallPalette.caller(null, brightness: brightness);
        expect(p.isDark, brightness == Brightness.dark);
        // 4.5 is the WCAG bar for text of this size.
        expect(_contrast(p.text, p.ground), greaterThanOrEqualTo(4.5));
        expect(_contrast(p.mutedText, p.ground), greaterThanOrEqualTo(4.5));
        expect(_contrast(p.text, p.control), greaterThanOrEqualTo(4.5));
        expect(_contrast(p.mutedText, p.control), greaterThanOrEqualTo(4.5));
        // The icons and the label of a filled round button.
        expect(_contrast(Colors.white, CallColors.declineRed),
            greaterThanOrEqualTo(4.5));
        expect(_contrast(Colors.white, CallColors.answerGreen),
            greaterThanOrEqualTo(4.5));
        expect(_contrast(Colors.white, p.glow), greaterThanOrEqualTo(4.5));
      });
    }

    test('the app accent replaces the default one', () {
      const accent = Color(0xFF0E7C86);
      final p = CallPalette.caller(null,
          branding: const CallBranding(accentColor: accent),
          brightness: Brightness.light);
      expect(p.glow, accent);
    });

    test('a theme given by the app still wins', () {
      final p = CallPalette.caller(
        CallerTheme(backgroundColor: const Color(0xFF000000)),
        brightness: Brightness.light,
      );
      expect(p.isDark, isTrue);
      expect(p.ground, const Color(0xFF000000));
    });
  });

  group('screens', () {
    Widget host(Widget child,
        {required Brightness brightness,
        TextDirection direction = TextDirection.ltr,
        double textScale = 1.0}) {
      return MediaQuery(
        data: MediaQueryData(
            platformBrightness: brightness,
            textScaler: TextScaler.linear(textScale)),
        child: MaterialApp(
          home: Directionality(
              textDirection: direction, child: Scaffold(body: child)),
        ),
      );
    }

    final screens = <String, Widget Function(CallPalette)>{
      'incoming': (p) => IncomingCallView(
          name: 'Mona Adel', palette: p, onAccept: () {}, onDecline: () {}),
      'incoming video': (p) => IncomingCallView(
          name: 'Mona Adel',
          palette: p,
          isVideo: true,
          onAccept: () {},
          onDecline: () {}),
      'calling': (p) => OutgoingCallView(
          name: 'Mona Adel',
          palette: p,
          onCancel: () {},
          onToggleMic: () {},
          onToggleSpeaker: () {}),
      'in a call': (p) => ActiveCallView(
          name: 'Mona Adel',
          duration: '02:14',
          palette: p,
          isAudioOn: true,
          isSpeakerOn: false,
          onToggleMic: () {},
          onToggleSpeaker: () {},
          onEndCall: () {}),
      'reconnecting': (p) => ActiveCallView(
          name: 'Mona Adel',
          duration: '02:14',
          palette: p,
          isAudioOn: false,
          isSpeakerOn: true,
          reconnecting: true,
          onToggleMic: () {},
          onToggleSpeaker: () {},
          onEndCall: () {}),
      'ended': (p) => EndedCallView(
          name: 'Mona Adel',
          duration: '02:14',
          palette: p,
          onClose: () {},
          onCallAgain: () {}),
    };

    Widget video(CallPalette p,
            {bool remoteOn = false,
            bool cameraOn = true,
            bool reconnecting = false,
            bool failed = false}) =>
        VideoCallView(
          name: 'Mona Adel',
          duration: '02:14',
          palette: p,
          remoteRenderer: null,
          localRenderer: null,
          isRemoteVideoOn: remoteOn,
          isRemoteCameraOn: cameraOn,
          isConnected: remoteOn,
          reconnecting: reconnecting,
          connectionFailed: failed,
          errorMessage: 'The video could not connect.',
          onRetry: () {},
          isFrontCameraSelected: true,
          isAudioOn: true,
          isVideoOn: true,
          isSpeakerOn: false,
          onToggleMic: () {},
          onToggleCamera: () {},
          onSwitchCamera: () {},
          onToggleSpeaker: () {},
          onEndCall: () {},
        );
    screens['video connecting'] = (p) => video(p);
    screens['video, their camera off'] =
        (p) => video(p, remoteOn: true, cameraOn: false);
    screens['video reconnecting'] =
        (p) => video(p, remoteOn: true, reconnecting: true);
    screens['video failed'] = (p) => video(p, failed: true);

    for (final entry in screens.entries) {
      for (final brightness in Brightness.values) {
        testWidgets(
            '${entry.key} fits a small phone with large text, ${brightness.name}, right to left',
            (tester) async {
          tester.view.physicalSize = const Size(320, 568);
          tester.view.devicePixelRatio = 1.0;
          addTearDown(tester.view.reset);
          await tester.pumpWidget(host(
            Builder(
                builder: (context) => entry
                    .value(CallPalette.caller(null, brightness: brightness))),
            brightness: brightness,
            direction: TextDirection.rtl,
            textScale: 1.4,
          ));
          await tester.pump(const Duration(milliseconds: 600));
          // A layout overflow is reported as an exception.
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('the buttons say what they do under them', (tester) async {
      await tester.pumpWidget(host(
        IncomingCallView(
            name: 'Mona Adel',
            palette: CallPalette.caller(null, brightness: Brightness.light),
            onAccept: () {},
            onDecline: () {}),
        brightness: Brightness.light,
      ));
      expect(find.text('Accept'), findsOneWidget);
      expect(find.text('Decline'), findsOneWidget);
      // Read aloud once, not twice.
      expect(find.bySemanticsLabel('Accept'), findsOneWidget);
    });

    testWidgets('the time of a finished call can be read on a light screen',
        (tester) async {
      final palette = CallPalette.caller(null, brightness: Brightness.light);
      await tester.pumpWidget(host(
        EndedCallView(
            name: 'Mona Adel',
            duration: '02:14',
            palette: palette,
            onClose: () {}),
        brightness: Brightness.light,
      ));
      final text = tester.widget<Text>(find.text('02:14'));
      expect(_contrast(text.style!.color!, palette.ground),
          greaterThanOrEqualTo(4.5));
    });

    testWidgets('taps reach the right button', (tester) async {
      var accepted = false, declined = false;
      await tester.pumpWidget(host(
        IncomingCallView(
            name: 'Mona Adel',
            palette: CallPalette.caller(null, brightness: Brightness.light),
            onAccept: () => accepted = true,
            onDecline: () => declined = true),
        brightness: Brightness.light,
      ));
      await tester.tap(find.text('Decline'));
      await tester.tap(find.text('Accept'));
      expect([accepted, declined], [true, true]);
    });
  });

  group('video call colours', () {
    // The screen of a video call that has no picture yet follows the phone.
    for (final brightness in Brightness.values) {
      testWidgets('without their picture it is ${brightness.name}',
          (tester) async {
        tester.view.physicalSize = const Size(360, 780);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(MaterialApp(
          home: Scaffold(
            body: VideoCallView(
              name: 'Mona Adel',
              duration: '02:14',
              palette: CallPalette.caller(null, brightness: brightness),
              remoteRenderer: null,
              localRenderer: null,
              isRemoteVideoOn: false,
              isFrontCameraSelected: true,
              isAudioOn: true,
              isVideoOn: true,
              isSpeakerOn: false,
              onToggleMic: () {},
              onToggleCamera: () {},
              onSwitchCamera: () {},
              onToggleSpeaker: () {},
              onEndCall: () {},
            ),
          ),
        ));
        await tester.pump(const Duration(milliseconds: 300));
        final backdrop = tester.widget<CallBackdrop>(find.byType(CallBackdrop));
        expect(backdrop.palette.isDark, brightness == Brightness.dark);
        expect(tester.takeException(), isNull);
      });
    }
  });

  group('initials', () {
    test('are the first letters of the first two words', () {
      expect(initialsOf('Mona Adel'), 'MA');
      expect(initialsOf('mona adel hassan'), 'MA');
      expect(initialsOf('Ahmed'), 'A');
      expect(initialsOf('منى عادل'), 'مع');
    });

    test('skip brackets and other marks', () {
      expect(initialsOf('Omar (test)'), 'OT');
      expect(initialsOf('"Sara" -Ali'), 'SA');
      expect(initialsOf('(!!) Sara'), 'S');
    });

    test('are a question mark when there is nothing to use', () {
      expect(initialsOf(''), '?');
      expect(initialsOf('   '), '?');
      expect(initialsOf('(!!)'), '?');
    });

    test('are the same in the small picture of a video call', () {
      expect(ContactAvatar.initialsOf('Omar (test)'), 'OT');
    });
  });

  group('the contact photo', () {
    Widget avatar() => MaterialApp(
          home: Scaffold(
            body: CallAvatar(
              name: 'Mona Adel',
              imageUrl: 'https://example.com/mona.jpg',
              palette: CallPalette.caller(null, brightness: Brightness.light),
            ),
          ),
        );

    tearDown(() => CallPhotoCheck.showCallPhotos = true);

    testWidgets('is asked for by default, with the initials under it',
        (tester) async {
      expect(CallPhotoCheck.showCallPhotos, isTrue);
      await tester.pumpWidget(avatar());
      expect(find.byType(AvatarPhoto), findsOneWidget);
      // Until it loads, or when it cannot be used, the initials are there.
      expect(find.text('MA'), findsOneWidget);
    });

    testWidgets('is not asked for when the app turns photos off',
        (tester) async {
      CallPhotoCheck.showCallPhotos = false;
      await tester.pumpWidget(avatar());
      expect(find.byType(AvatarPhoto), findsNothing);
      expect(find.text('MA'), findsOneWidget);
    });

    testWidgets('a contact with no picture shows initials', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: CallAvatar(
                name: 'Mona Adel',
                palette:
                    CallPalette.caller(null, brightness: Brightness.light))),
      ));
      expect(find.byType(AvatarPhoto), findsNothing);
      expect(find.text('MA'), findsOneWidget);
    });
  });

  group('messages and permissions', () {
    testWidgets('a message with a button shows it and runs it once',
        (tester) async {
      final key = GlobalKey<NavigatorState>();
      await tester.pumpWidget(MaterialApp(
          navigatorKey: key, home: const Scaffold(body: SizedBox())));
      var opened = 0;
      CallToast.show(key, 'Allow the microphone in Settings.',
          action:
              CallToastAction(label: 'Open settings', onTap: () => opened++));
      await tester.pump();
      expect(find.text('Allow the microphone in Settings.'), findsOneWidget);
      await tester.tap(find.text('Open settings'));
      await tester.pump();
      expect(opened, 1);
      // Pressing it closes the message.
      expect(find.text('Open settings'), findsNothing);
    });

    testWidgets('a plain message has no button and goes away', (tester) async {
      final key = GlobalKey<NavigatorState>();
      await tester.pumpWidget(MaterialApp(
          navigatorKey: key, home: const Scaffold(body: SizedBox())));
      CallToast.show(key, 'No internet connection.');
      await tester.pump();
      expect(find.text('No internet connection.'), findsOneWidget);
      expect(find.text('Open settings'), findsNothing);
      await tester.pump(const Duration(seconds: 5));
      expect(find.text('No internet connection.'), findsNothing);
    });

    testWidgets('the lock-screen question returns the answer', (tester) async {
      bool? answer;
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () async => answer = await showLockScreenPrompt(
                  context,
                  accent: const Color(0xFF2F5BEA)),
              child: const Text('ask'),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('ask'));
      await tester.pumpAndSettle();
      expect(find.text(CallLabels.current.lockScreenTitle), findsOneWidget);
      await tester.tap(find.text(CallLabels.current.notNow));
      await tester.pumpAndSettle();
      expect(answer, isFalse);
      await tester.tap(find.text('ask'));
      await tester.pumpAndSettle();
      await tester.tap(find.text(CallLabels.current.allow));
      await tester.pumpAndSettle();
      expect(answer, isTrue);
    });
  });
}
