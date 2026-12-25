// Draws the call screens to PNG files so they can be looked at without a phone.
//
//   CALLORA_RENDER_DIR=out flutter test tool/render/render_screens_test.dart
//
// It does nothing without CALLORA_RENDER_DIR. Fonts come from the Flutter SDK
// (CALLORA_FONT_DIR, default <flutter>/bin/cache/artifacts/material_fonts); they
// have no Arabic, so right-to-left is shown with English words.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:callora/callora.dart';
import 'package:callora/src/widgets/video_call_view.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Future<void> _font(String family, List<String> files) async {
  final loader = FontLoader(family);
  for (final file in files) {
    loader.addFont(Future.value(ByteData.sublistView(File(file).readAsBytesSync())));
  }
  await loader.load();
}

void main() {
  final out = Platform.environment['CALLORA_RENDER_DIR'];
  final fonts = Platform.environment['CALLORA_FONT_DIR'] ??
      'D:/flutter/bin/cache/artifacts/material_fonts';
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    if (out == null) return;
    Directory(out).createSync(recursive: true);
    await _font('Roboto', [
      '$fonts/roboto-regular.ttf',
      '$fonts/roboto-medium.ttf',
      '$fonts/roboto-bold.ttf',
      '$fonts/roboto-black.ttf',
    ]);
    await _font('MaterialIcons', ['$fonts/materialicons-regular.otf']);
  });

  Future<void> shoot(
    WidgetTester tester,
    String name,
    Widget Function(CallPalette) screen, {
    required bool dark,
    TextDirection direction = TextDirection.ltr,
    Color? accent,
  }) async {
    tester.view.physicalSize = const Size(360, 780);
    tester.view.devicePixelRatio = 1.0;
    tester.platformDispatcher.platformBrightnessTestValue =
        dark ? Brightness.dark : Brightness.light;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    CallBranding.current = CallBranding(appName: 'Your App', accentColor: accent);
    final key = GlobalKey();
    await tester.pumpWidget(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(fontFamily: 'Roboto'),
      home: Directionality(
        textDirection: direction,
        child: RepaintBoundary(key: key, child: Scaffold(body: screen(CallPalette.caller(null, brightness: dark ? Brightness.dark : Brightness.light)))),
      ),
    ));
    await tester.pump(const Duration(milliseconds: 900));
    final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(key));
    await tester.runAsync(() async {
      final image = await boundary.toImage();
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$out/$name.png').writeAsBytesSync(bytes!.buffer.asUint8List());
    });
  }

  final screens = <String, Widget Function(CallPalette)>{
    'incoming': (p) => IncomingCallView(name: 'Mona Adel', palette: p, onAccept: () {}, onDecline: () {}),
    'calling': (p) => OutgoingCallView(name: 'Mona Adel', palette: p, onCancel: () {}, onToggleMic: () {}, onToggleSpeaker: () {}),
    'incall': (p) => ActiveCallView(name: 'Mona Adel', duration: '02:14', palette: p, isAudioOn: true, isSpeakerOn: false, onToggleMic: () {}, onToggleSpeaker: () {}, onEndCall: () {}),
    'reconnecting': (p) => ActiveCallView(name: 'Mona Adel', duration: '02:14', palette: p, isAudioOn: false, isSpeakerOn: true, reconnecting: true, onToggleMic: () {}, onToggleSpeaker: () {}, onEndCall: () {}),
    'ended': (p) => EndedCallView(name: 'Mona Adel', duration: '02:14', palette: p, onClose: () {}, onCallAgain: () {}),
  };

  Widget video(CallPalette p, {bool remoteOn = false, bool cameraOn = true, bool connected = false, bool reconnecting = false, bool failed = false}) => VideoCallView(
        name: 'Mona Adel',
        duration: '02:14',
        palette: p,
        remoteRenderer: null,
        localRenderer: null,
        isRemoteVideoOn: remoteOn,
        isRemoteCameraOn: cameraOn,
        isConnected: connected,
        reconnecting: reconnecting,
        connectionFailed: failed,
        errorMessage: 'The video could not connect. Check your network and try again.',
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
  screens['incoming_video'] = (p) => IncomingCallView(name: 'Mona Adel', palette: p, isVideo: true, onAccept: () {}, onDecline: () {});
  screens['video_connecting'] = (p) => video(p);
  screens['video_camera_off'] = (p) => video(p, remoteOn: true, cameraOn: false, connected: true);
  screens['video_reconnecting'] = (p) => video(p, remoteOn: true, connected: true, reconnecting: true);
  screens['video_failed'] = (p) => video(p, failed: true);

  for (final entry in screens.entries) {
    testWidgets('draws ${entry.key}', (tester) async {
      if (out == null) return;
      await shoot(tester, '${entry.key}_light', entry.value, dark: false);
      await shoot(tester, '${entry.key}_dark_rtl', entry.value, dark: true, direction: TextDirection.rtl, accent: const Color(0xFF0E7C86));
    });
  }
}
