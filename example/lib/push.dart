// Firebase is optional. Without its config files the app still works, and calls
// ring only while it is open.
import 'dart:io';
import 'dart:ui';

import 'package:callora/callora.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:material_ui/material_ui.dart';

bool pushAvailable = false;

@pragma('vm:entry-point')
Future<void> _onBackgroundMessage(RemoteMessage message) async {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  await Firebase.initializeApp();
  if (await Callora.handlePush(message.data)) {
    // So Accept and Decline work while the app is closed.
    if (Platform.isAndroid) setupCallEvents();
  }
}

Future<void> initPush() async {
  try {
    await Firebase.initializeApp();
    FirebaseMessaging.onBackgroundMessage(_onBackgroundMessage);
    FirebaseMessaging.onMessage.listen((message) {
      Callora.handlePush(message.data);
    });
    // ignore: deprecated_member_use
    FirebaseMessaging.instance.onTokenRefresh.listen(Callora.updatePushToken);
    pushAvailable = true;
  } catch (e) {
    debugPrint('Push is off (Firebase is not configured): $e');
  }
}

/// This phone's push token. The package sends it to the call server.
///
/// firebase_messaging 17 marks this deprecated in favour of installation ids
/// (`register` / `onRegistered`). The server sends to registration tokens, so
/// moving over needs a server change that has not been checked yet.
Future<String?> pushToken() =>
    // ignore: deprecated_member_use
    FirebaseMessaging.instance.getToken();

/// Asks to show notifications, and leaves the topic earlier builds listened
/// on, so the phone is not rung twice.
Future<void> preparePush(String uuid) async {
  if (!pushAvailable) return;
  try {
    await FirebaseMessaging.instance.requestPermission();
    await FirebaseMessaging.instance.unsubscribeFromTopic(uuid);
  } catch (e) {
    debugPrint('Could not prepare call pushes: ${e.runtimeType}');
  }
}
