import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:callora/callora.dart';
import 'package:callora/src/call_session_store.dart';
import 'package:callora/src/handle_incoming_call_notification.dart'
    show CallingKitService;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    CallBranding.current = const CallBranding();
    CallLabels.provider = () => const CallLabels();
  });

  Widget wrap(
    Widget child, {
    TextDirection textDirection = TextDirection.ltr,
  }) {
    return MaterialApp(
      home: Directionality(
        textDirection: textDirection,
        child: Scaffold(body: child),
      ),
    );
  }

  group('CallHeader', () {
    testWidgets('renders app name and default subtitle without logo',
        (tester) async {
      final palette = CallPalette.caller(null);
      await tester.pumpWidget(
        wrap(
          CallHeader(
            palette: palette,
            branding: const CallBranding(appName: 'Your App'),
          ),
        ),
      );

      // One centred line: "App name · Voice call".
      expect(
        find.text('Your App · ${CallLabels.current.voiceCall}'),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('brand-logo')), findsNothing);
    });

    testWidgets(
        'renders app name and logo in LTR with the logo before the text',
        (tester) async {
      final branding = CallBranding(
        appName: 'Your App',
        logo: (_, size) => SizedBox.square(
          key: const ValueKey('brand-logo'),
          dimension: size,
        ),
      );
      final palette = CallPalette.caller(null, branding: branding);

      await tester.pumpWidget(
        wrap(
          CallHeader(palette: palette, branding: branding),
          textDirection: TextDirection.ltr,
        ),
      );

      final line = 'Your App · ${CallLabels.current.voiceCall}';
      expect(find.text(line), findsOneWidget);
      expect(find.byKey(const ValueKey('brand-logo')), findsOneWidget);

      final logoRect = tester.getRect(find.byKey(const ValueKey('brand-logo')));
      final nameRect = tester.getRect(find.text(line));
      expect(logoRect.left, lessThan(nameRect.left));
    });

    testWidgets('renders app name and logo in RTL with logo on the right',
        (tester) async {
      CallLabels.provider =
          () => CallLabels.forLanguage('ar');
      final branding = CallBranding(
        appName: 'اسم تطبيقك',
        logo: (_, size) => SizedBox.square(
          key: const ValueKey('brand-logo'),
          dimension: size,
        ),
      );
      final palette = CallPalette.caller(null, branding: branding);

      await tester.pumpWidget(
        wrap(
          CallHeader(palette: palette, branding: branding),
          textDirection: TextDirection.rtl,
        ),
      );

      final line = 'اسم تطبيقك · ${CallLabels.current.voiceCall}';
      expect(find.text(line), findsOneWidget);
      expect(find.byKey(const ValueKey('brand-logo')), findsOneWidget);

      final logoRect = tester.getRect(find.byKey(const ValueKey('brand-logo')));
      final nameRect = tester.getRect(find.text(line));
      // RTL: the logo leads, so it sits on the right of the text.
      expect(logoRect.left, greaterThan(nameRect.left));
    });
  });

  group('Call screens & actions', () {
    testWidgets('ActiveCallView has speaker, mute and end buttons, no keypad',
        (tester) async {
      final palette = CallPalette.caller(null);

      await tester.pumpWidget(
        wrap(
          ActiveCallView(
            name: 'Alex Morgan',
            duration: '00:42',
            palette: palette,
            branding: const CallBranding(appName: 'Your App'),
            isAudioOn: true,
            isSpeakerOn: false,
            onToggleMic: () {},
            onToggleSpeaker: () {},
            onEndCall: () {},
          ),
        ),
      );

      // Buttons are icons; their names are read aloud, not drawn.
      expect(find.byIcon(Icons.volume_up_rounded), findsOneWidget);
      expect(find.byIcon(Icons.mic_rounded), findsOneWidget);
      expect(find.byIcon(Icons.call_end_rounded), findsOneWidget);
      expect(find.bySemanticsLabel('Speaker'), findsOneWidget);
      expect(find.bySemanticsLabel('Mute'), findsOneWidget);
      expect(find.text('Keypad'), findsNothing);
    });

    testWidgets(
        'IncomingCallView shows the app line, caller and status, no extra hints',
        (tester) async {
      CallLabels.provider =
          () => CallLabels.forLanguage('ar');
      final palette = CallPalette.receiver(null);

      await tester.pumpWidget(
        wrap(
          IncomingCallView(
            name: 'إيما ويلسون',
            palette: palette,
            branding: const CallBranding(appName: 'اسم تطبيقك - السائق'),
            onAccept: () {},
            onDecline: () {},
          ),
          textDirection: TextDirection.rtl,
        ),
      );

      final labels = CallLabels.current;
      expect(find.textContaining('اسم تطبيقك - السائق'), findsOneWidget);
      expect(find.text('إيما ويلسون'), findsOneWidget);
      expect(find.text(labels.incomingCall), findsOneWidget);
      // The native-style screen has no role line, pickup prompt or safety hint.
      expect(find.text(labels.incomingPrompt), findsNothing);
      expect(find.text('أجب فقط عندما يكون ذلك آمنًا'), findsNothing);
    });

    testWidgets('EndedCallView shows the result and fires close / call again',
        (tester) async {
      CallLabels.provider =
          () => CallLabels.forLanguage('ar');
      var closed = false;
      var redialed = false;
      final palette = CallPalette.caller(null);

      await tester.pumpWidget(
        wrap(
          EndedCallView(
            name: 'أليكس مورغان',
            duration: '00:42',
            palette: palette,
            branding: const CallBranding(appName: 'اسم تطبيقك'),
            onClose: () => closed = true,
            onCallAgain: () => redialed = true,
          ),
          textDirection: TextDirection.rtl,
        ),
      );

      final labels = CallLabels.current;
      expect(find.text(labels.callEnded), findsOneWidget);
      expect(find.text('00:42'), findsOneWidget);

      final closeText = labels.close;
      await tester.tap(find.text(closeText));
      expect(closed, isTrue);

      await tester.tap(find.text(labels.callAgain));
      expect(redialed, isTrue);
    });

    testWidgets(
        'CallAvatar renders initials instead of the photo or the header logo when photos are off',
        (tester) async {
      CallPhotoCheck.showCallPhotos = false;
      addTearDown(() => CallPhotoCheck.showCallPhotos = true);
      final branding = CallBranding(
        appName: 'Your App',
        logo: (_, size) => SizedBox.square(
          key: const ValueKey('brand-logo'),
          dimension: size,
        ),
      );
      final palette = CallPalette.caller(null, branding: branding);

      await tester.pumpWidget(
        wrap(
          CallAvatar(
            name: 'Alex Morgan',
            imageUrl: 'https://example.com/caller.jpg',
            palette: palette,
            branding: branding,
          ),
        ),
      );

      expect(find.text('AM'), findsOneWidget);
      expect(find.byKey(const ValueKey('brand-logo')), findsNothing);
      expect(find.byType(Image), findsNothing);
    });
  });

  group('Closed-app background ring branding', () {
    const channel = MethodChannel('flutter_callkit_incoming');
    final recordedCalls = <MethodCall>[];

    setUp(() {
      recordedCalls.clear();
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, (call) async {
        recordedCalls.add(call);
        return null;
      });
    });

    tearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(channel, null);
    });

    test('reads saved appName, language, logoUrl and logoAsset when closed',
        () async {
      await CallSessionStore.saveLanguage('ar');
      await CallSessionStore.saveBranding(
        appName: 'اسم تطبيقك - السائق',
        logoUrl: 'https://cdn.example.com/brand_logo.png',
        logoAsset: 'assets/images/brand_icon.png',
        accentColorValue: 0xFF0E7C66,
      );

      // Simulate a terminated app background isolate: in-memory singletons
      // hold only their empty defaults.
      CallBranding.current = const CallBranding();
      CallLabels.provider = () => const CallLabels();

      await CallingKitService.showCallkitIncoming({
        'callId': 'call-bg-101',
        'callerId': 'u-1',
        'receiverId': 'u-2',
        'callerName': 'إيما ويلسون',
        'callType': 'voice',
      });

      expect(recordedCalls, hasLength(1));
      expect(recordedCalls.single.method, 'showCallkitIncoming');
      final args =
          Map<String, dynamic>.from(recordedCalls.single.arguments as Map);

      expect(args['appName'], 'اسم تطبيقك - السائق');
      expect(args['appName'], isNot('MyApp'));
      expect(args['handle'], 'مكالمة واردة');
      expect(args['textAccept'], 'رد');
      expect(args['textDecline'], 'رفض');
      expect(args['avatar'], 'https://cdn.example.com/brand_logo.png');

      final extra = Map<String, dynamic>.from(args['extra'] as Map);
      expect(extra['logoAsset'], 'assets/images/brand_icon.png');
      expect(extra['appName'], 'اسم تطبيقك - السائق');

      final android = Map<String, dynamic>.from(args['android'] as Map);
      expect(android['actionColor'], '#0E7C66');
    });
  });
}
