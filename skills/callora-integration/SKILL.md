---
name: callora-integration
description: Adds Callora voice and video calls to a Flutter app. Use when the user wants calls, an incoming-call screen, or the `callora` package in a Flutter project.
---

# Add Callora calls to a Flutter app

Callora gives a Flutter app voice and video calls between two of its users,
with an incoming-call screen that works with the app open, in the background,
locked or closed. The app writes four calls; the package does the rest.

The full guide is `README.md` in this repository. Read the section named in each
step before you change that part. Do not guess platform settings.

## Before you start

Ask the user for these, and never invent them:

- Their Callora **app id** and **secret** (console: https://console.calloralabs.com.de).
  The secret belongs on the user's own server only. Never put it in the Flutter app.
- The call server address (`socketServerUrl`) and the API address used for
  `iceServersUrl` (`<api>/webrtc/ice-servers`).
- Their own Firebase project (`google-services.json`, `GoogleService-Info.plist`).
  Never commit those files or print their contents.

## Steps

1. **Add the package** (README section 1). From GitHub:

   ```yaml
   dependencies:
     callora:
       git:
         url: https://github.com/ahmedalam782/callora-package.git
     firebase_core: ^5.2.0
     firebase_messaging: ^17.1.0
   ```

   Then run `flutter pub get`.

2. **Android** (section 2): `minSdk = 26` or higher; follow the README for the
   manifest and ProGuard rules.
3. **iOS** (section 3): iOS 15+, push and VoIP capabilities, CallKit. Follow the
   README exactly, including the part about the fake "Call" banner.
4. **Firebase handlers in `main.dart`** (section 5). The background handler must
   call `DartPluginRegistrant.ensureInitialized()` or Accept and Decline fail
   when the app was closed. Register it before `runApp`.
5. **Start the service after login** (sections 6 and quick start), on every app
   start while the user is signed in:

   ```dart
   Callora.initialize(
     socketServerUrl: socketUrl,
     currentUserId: userId,
     navigatorKey: navigatorKey,            // the MaterialApp's key
     appName: appName,
     accentColor: accentColor,
     iceServersUrl: '$apiUrl/webrtc/ice-servers',
     tokenProvider: () async => callToken,  // from the user's own server
     pushTokenProvider: () => FirebaseMessaging.instance.getToken(),
   );
   FirebaseMessaging.instance.onTokenRefresh.listen(Callora.updatePushToken);
   ```

   In both FCM handlers (foreground and background), first:
   `if (await Callora.handlePush(message.data)) return;`

6. **Make and end calls** (section 7):

   ```dart
   Callora.startCall(
     receiverId: otherUserId, callerId: myUserId,
     callType: CallType.audio,   // or video, or audioVideo
     receiverName: name,
   );
   await Callora.logout();       // on logout
   ```

7. **The user's own server** gets the call token for a signed-in user from
   Callora and hands it to the app (never the secret):

   ```http
   POST /api/server/token
   Authorization: Basic base64(appId:secret)

   { "userId": "u-42", "name": "Display name", "image": "https://..." }
   ```

   The answer is `{ "token": "...", "expiresIn": 86400 }`. `tokenProvider` is
   asked on every connection, so return a fresh token when the old one is close
   to expiring. A user can be called only once Callora knows them; register users
   who have not signed in yet with `PUT /api/server/users/{userId}`.

8. **Ringing a closed Android app** needs the user's Firebase service account
   given to the Callora service operator. It is a secret: tell the user to do
   that themselves, and do not read or print it.

## Check your work

- `flutter analyze` is clean.
- Run the checklist in README section 9 on two real phones. Calls ring with the
  app open, in the background and closed; Accept, Decline and end work on both sides.
- Voice is the dependable call type. Test video on two phones before promising it.

## Rules

- Never put the app secret, a service-account file or a token in the Flutter
  source, a log or a commit.
- Do not change the package's own files to work around a setup error. Fix the
  app's setup; if the package itself is wrong, say so and stop.
- The package is licensed for use with the Callora service only (see `LICENSE`).
