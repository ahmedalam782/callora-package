# callora

Voice and video calls between two users of an app (WebRTC + a socket server),
with an incoming-call screen that works with the app open, in the background,
locked or closed. This is the **only** documentation file of the package: copy
the `callora` folder into another app and follow it from top to bottom.

**Using an AI coding agent?** Give it `skills/callora-integration/SKILL.md` from this repository. It adds Callora to your Flutter app for you, step by step.

Package version 3.0.0 · Flutter >= 3.3, Dart ^3.4.3 · Android `minSdk 26` · iOS 15+

Two users who call each other must use the **same call server** and share one
space of **user ids** (`uuId`): a call is addressed to a user id. If they use two
different apps, each app has its own Firebase app and its own APNs setup.

## Quick start (what the app writes)

The package does the rest (permissions, network checks, TURN servers, messages,
push handling). The app only calls four things:

```dart
// 1. After login, on every app start:
Callora.initialize(
  socketServerUrl: socketUrl,
  currentUserId: userId,                  // the user's uuId
  navigatorKey: navigatorKey,             // key of the app's MaterialApp
  appName: appName,
  accentColor: accentColor,
  iceServersUrl: '$apiUrl/webrtc/ice-servers',
  tokenProvider: () async => callToken,   // the user's call token
  // Android: so a closed app can be rung.
  pushTokenProvider: () => FirebaseMessaging.instance.getToken(),
);
// and, once, for tokens Firebase replaces:
FirebaseMessaging.instance.onTokenRefresh.listen(Callora.updatePushToken);

// 2. In both FCM handlers (foreground and background), first:
if (await Callora.handlePush(message.data)) return;

// 3. To call someone:
Callora.startCall(
  receiverId: otherUuId, callerId: myUuId,
  callType: CallType.audio, receiverName: name,
);

// 4. On logout:
await Callora.logout();
```

Then do the native setup: section 2 (Android), section 3 (iOS) and section 5
(the background handler needs `DartPluginRegistrant.ensureInitialized()`).

---

## 1. Add the package

1. Copy the `callora` folder next to the app's `lib`, `android`, `ios`.
2. `pubspec.yaml`:

```yaml
dependencies:
  callora:
    path: callora
  firebase_core: ^5.2.0
  firebase_messaging: ^17.1.0
```

3. `flutter pub get`.

The package brings `flutter_webrtc`, `socket_io_client`, `shared_preferences`,
`just_audio`, `wakelock_plus`, `permission_handler`, `package_info_plus` and its
own Android / iOS code. The app needs Firebase (FCM) with `google-services.json`
and `GoogleService-Info.plist`.

---

## 2. Android

`android/app/build.gradle`: `minSdk = 26` or higher.

The package manifest already merges its call activity, receiver, service and
most permissions. Make sure the **app** manifest also has:

```xml
<uses-permission android:name="android.permission.WAKE_LOCK" />
<uses-permission android:name="android.permission.USE_FULL_SCREEN_INTENT" />
```

and that no merged permission is removed with `tools:node="remove"`
(`INTERNET`, `RECORD_AUDIO`, `CAMERA`, `POST_NOTIFICATIONS`, `VIBRATE`,
`MODIFY_AUDIO_SETTINGS`, `ACCESS_NETWORK_STATE`).

What the user is asked: microphone (first call), camera (first video call),
notifications (Android 13+). **"Display over other apps" is not asked**: do not
call `Callora.askForLockScreenCalls`. A call rings through its
full-screen notification.

How a call shows on Android:

| App state | What the user sees |
|---|---|
| Open | The Flutter call screen (same design everywhere) with its own ringtone |
| Background (unlocked) | A heads-up notification with Decline / Answer |
| Locked or closed | A full-screen native call page in the same design (app name, caller, pulsing avatar, Decline / Answer) |

Phone settings (Xiaomi, Huawei, Oppo, Vivo, Samsung): turn **Autostart** on and
set battery to **Unrestricted**, or nothing rings with the app closed.

Google Play: say the app makes calls (needed for `USE_FULL_SCREEN_INTENT` from
Android 14).

Language: when `initialize` gets no `languageCode`, `labelsProvider` or `role`,
the words on the call screens and in the ring notification follow the phone's
language (Arabic on an Arabic phone, English otherwise). Give any of the three
and your app decides.

For an app that is Arabic only, pass `languageCode: 'ar'` to `initialize`: the
call screens, the messages and the ring notification are Arabic on every phone.

Sounds: the package ships its own ringtone, caller tone and missed-call sound,
so an app needs no sound file. To use your own ringtone on Android, put a file
named `callora_ringtone` (`.wav`, `.mp3` or `.ogg`) in the app's
`android/app/src/main/res/raw/`; it replaces the package's. The missed-call
sound has the same override, named `callora_missed`. In a release build, keep a
file you add from the resource shrinker with a `res/raw/keep.xml`
(`tools:keep="@raw/callora_ringtone"`). Inside the app (a call that rings
while the app is open, and the tone the caller hears) the sounds are Flutter
assets: declare yours in the app's `pubspec.yaml` and call
`CallSounds.configure(ringtoneAsset: ..., ringbackAsset: ...)` before the
first call. They loop until the ring ends. The sounds are made by
`tool/sounds/make_sounds.py` from arithmetic alone: no recording is used.

---

## 3. iOS

1. Xcode > Runner > Signing & Capabilities: add **Push Notifications** and
   **Background Modes** (Audio, **Voice over IP**, Remote notifications).
2. `ios/Runner/Info.plist`:

```xml
<key>UIBackgroundModes</key>
<array>
  <string>audio</string>
  <string>voip</string>
  <string>remote-notification</string>
</array>
<key>NSMicrophoneUsageDescription</key>
<string>The microphone is used for calls.</string>
<key>NSCameraUsageDescription</key>
<string>The camera is used for video calls.</string>
```

If the app already has `UIBackgroundModes`, add the three values; do not
replace the array.

3. `Runner.entitlements` needs `aps-environment`.
4. Deployment target iOS 15.0 or higher (Podfile and Xcode), then `pod install`.
5. `ios/Runner/AppDelegate.swift`: add PushKit and hand every VoIP push to the
   plugin. Report to CallKit at once, or iOS stops sending VoIP pushes.

```swift
import PushKit
import CallKit
import callora

// inside AppDelegate:
var voipRegistry: PKPushRegistry!

// call from didFinishLaunchingWithOptions, before super.application(...)
func setupPushKit() {
    voipRegistry = PKPushRegistry(queue: DispatchQueue.main)
    voipRegistry.delegate = self
    voipRegistry.desiredPushTypes = [.voIP]
}

extension AppDelegate: PKPushRegistryDelegate {
    func pushRegistry(_ registry: PKPushRegistry,
                      didUpdate pushCredentials: PKPushCredentials,
                      for type: PKPushType) {
        let token = pushCredentials.token.map { String(format: "%02x", $0) }.joined()
        CalloraPlugin.shared.updateVoipToken(token)
    }

    func pushRegistry(_ registry: PKPushRegistry,
                      didReceiveIncomingPushWith payload: PKPushPayload,
                      for type: PKPushType,
                      completion: @escaping () -> Void) {
        CalloraPlugin.shared.handleVoipPush(payload.dictionaryPayload, completion: completion)
    }

    func pushRegistry(_ registry: PKPushRegistry, didInvalidatePushTokenFor type: PKPushType) {
        CalloraPlugin.shared.updateVoipToken(nil)
    }
}
```

6. A closed or background iPhone only rings from an **APNs VoIP push** sent by
   the backend (topic = bundle id + `.voip`). FCM cannot wake a closed iPhone.
   Test on a real iPhone: the simulator gets no VoIP push. The package sends
   `register-voip-token` with `{ userId, token, platform, bundleId, topic }`, so
   the backend uses this app's own topic (two apps that call each other have
   different bundle ids). A build run from Xcode gets a **sandbox** token and a
   TestFlight / App Store build a **production** token: the backend must send to
   the matching Apple server.
7. For the package's ringtone on iOS, copy `ios/ringtone.caf` of this package
   into `ios/Runner` and add it to the Runner target (or add your own file with
   that name; up to 30 s). Without it iOS plays its default ringtone: the Android
   sound does not carry over, and the backend has no part in it. The CallKit
   icon is built from `AppIcon`.

### Answering on the iPhone's own call screen (app closed)

The native Accept does not open the app, and a backgrounded Flutter app draws
no frames, so the call screen cannot send `accept-call` or open the microphone.
The package therefore answers without a screen (`native_call/early_answer.dart`):

- It sends `joinCallRoom` and `accept-call` at once, so the caller stops ringing.
- **Voice call:** it opens the microphone and the WebRTC connection itself,
  answers the caller's offer and takes their ICE candidates, so both people can
  talk before the app is opened. When the app opens, the call screen takes over
  that connection (`EarlyAnswer.takeSession`); it never sends a second
  `accept-call` and never opens a second connection.
- **Video call:** the picture needs the screen. The offer and ICE candidates are
  kept until the app is opened.
- A `callEnded` that arrives meanwhile is kept too, so the screen closes at once
  instead of freezing on "connecting".
- **End** pressed on the native page sends `end-call`, so the other phone stops.
- The package keeps waiting for the call screen while the app is in the
  background. If the screen still cannot open after 30 s with the app in front,
  the call is declined.
- For this to work after a cold start, call `initialize` at launch when a user
  is signed in, not only from a page. Calling it again for the same user keeps
  the socket. If the app opens on a page it will replace (a splash screen),
  pass `canShowCallScreen` so the call screen waits until that page is gone.
- `accept-call` is only sent over the app's own socket: it waits for the
  connection instead of using a temporary one.

iOS cannot open an app from the background, so the app is not brought to the front.

### Avoiding the fake "Call" banner

iOS requires every VoIP push to report a call. A push that has nothing to ring
(a duplicate of a call already shown, or a stop push for an ended call) makes the
plugin show and end a placeholder call titled "Call". To keep it rare:

- The package sends `app-state` (`foreground` / `background`) over the socket
  (`services/app_state_reporter.dart`) once after connecting, on every reconnect
  and on every state change. The backend skips the VoIP push while the app is in
  front. Only a fully active app counts as `foreground`.
- A VoIP push for a call CallKit already has is reported with that call's own
  UUID: CallKit refuses it and shows nothing.
- After logout a VoIP push does not ring (the plugin checks the saved call user).
  The backend must also stop sending it: `unregister-voip-token` is sent on
  logout, over a short connection if the socket is down.

Ask for notifications **once**. On iPhone do not call both
`FlutterLocalNotificationsPlugin...requestPermissions` and
`FirebaseMessaging.requestPermission` blindly, and pass
`askNotificationPermission: false` to `initialize` if the app asks itself.

---

## 4. Dart: the incoming-call push handler

There is nothing to write: `Callora.handlePush(message.data)` turns a push
into a ring, stops the ring when the push says the call is over (`callStatus`
`call_cancelled`, `call_missed`, `rejected`, `call_ended`), does nothing after
logout, and returns `true` when the push was a call.

## 5. Dart: FCM handlers (`main.dart`)

The background handler **must** call `DartPluginRegistrant.ensureInitialized()`,
or Accept and Decline fail when the app was terminated.

```dart
@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage message) async {
  WidgetsFlutterBinding.ensureInitialized();
  DartPluginRegistrant.ensureInitialized();
  if (Firebase.apps.isEmpty) {
    await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  }
  if (await Callora.handlePush(message.data)) {
    if (Platform.isAndroid) setupCallEvents(); // so Accept / Decline work
    return;
  }
  // ...your normal notification handling
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  // Register before runApp so Android can wake the app for a call.
  FirebaseMessaging.onBackgroundMessage(firebaseMessagingBackgroundHandler);
  FirebaseMessaging.onMessage.listen((message) async {
    if (await Callora.handlePush(message.data)) return;
    // ...your normal foreground handling
  });
  runApp(const MyApp());
}
```

Call pushes must be **data-only**, `priority: high`, with no `notification`
block. Ask for notification permission (`FirebaseMessaging.instance.requestPermission()`)
after login.

---

## 6. Dart: start the calling service after login

This is **all** the app does. Call it on each app start while the user is
signed in, not before login. `navigatorKey` is the key of the app's
`MaterialApp` (with go_router use `router.navigatorKey`).

```dart
Callora.initialize(
  socketServerUrl: socketUrl,          // the call server
  currentUserId: userId,               // the user's uuId
  navigatorKey: navigatorKey,
  appName: appName,                    // call header; refreshed from the platform
  accentColor: const Color(0xFF2F5BEA),
  fontFamily: 'Hanimation Arabic',     // optional
  iceServersUrl: '$apiBaseUrl/webrtc/ice-servers', // the package calls it
  // The signed-in user's call token, from your server. Asked on every
  // connection: return a renewed one when the old one is about to expire.
  tokenProvider: () async => callToken,
  // Android: this phone's push token (see below).
  pushTokenProvider: () => FirebaseMessaging.instance.getToken(),
  askNotificationPermission: false,    // true only if the app does not ask
);
```

**Push token (Android).** Without it a closed app is not rung. The package does
not depend on Firebase: you give it the token, and it sends it to the call
server, again on each connection, and removes it on `logout`. Firebase replaces
tokens now and then, so also listen once, where you set up Firebase:

```dart
FirebaseMessaging.instance.onTokenRefresh.listen(Callora.updatePushToken);
```

`firebase_messaging` 17 marks `getToken` and `onTokenRefresh` deprecated in
favour of installation ids (`register` / `onRegistered`). The call server needs
the registration token, so keep using these two (add
`// ignore: deprecated_member_use`). iOS needs nothing here: it uses the VoIP
token (section 3).

The call server sends with **your** Firebase project's service account, which
you give to the service operator. If an earlier version of your app subscribed
to a topic for calls, unsubscribe from it.

What the package now does by itself, so the app has no calling helper class:
- asks for the microphone once after `initialize`, and again (with the camera
  for video) before every call;
- checks the ids, internet and the call socket before a call and shows the
  reason itself (a small message over the app, in the app's language);
- signs the call connection with `tokenProvider`'s token. If the server
  refuses it, the package asks for the token again and retries (after 2, 5, 15,
  30, then every 60 s); `Callora.socketService.lastError` says why. It keeps the
  last token on the phone so a call can be declined while the app is closed,
  and removes it on `logout`;
- calls `iceServersUrl` with `iceServersHeaders` (or, without them, with the
  same token as `Authorization: Bearer`), keeps the STUN / TURN list in
  memory, renews it 15 minutes before it expires, and clears it on `logout`.
  If the request fails it falls back to public STUN and tells the user;
- picks the language from the app's `Localizations`, and the role words from
  `role`;
- reads the real app name from the platform (`package_info_plus`).

Still optional: `labelsProvider` (your own words), `branding` (full
`CallBranding`), `iceServersProvider` (your own loader instead of
`iceServersUrl`), `onCallError` (your own toast instead of the built-in one),
`callTheme`, `languageCode`.

Branding notes:
- The header is one centred line: the logo and "App name · Voice call". With no
  logo configured the package draws its **built-in call mark**
  (`CallLogoMark`, drawn in code on Flutter and a vector drawable on the native
  Android page), so the app needs no logo file. Give your own with
  `CallBranding.logo`, `logoAsset` or `logoUrl` to replace it.
- The avatar is the contact's photo when they have a usable one, inside a ring
  in `accentColor`, and their initials otherwise (no photo, a QR code or
  barcode, a failed load). A ringing call has one soft wave round it, and a live
  call shows bars under the timer that move when someone talks. Set
  `CallPhotoCheck.showCallPhotos = false` for initials for everyone.
- The package saves `appName`, role and prompt text so the closed-app call page
  shows them.
- Words on the screens: every line can be changed with `labelsProvider` and
  `CallLabels.copyWith(...)`, for example `contactRole: 'Support agent'` or
  `incomingPrompt: 'Calling about your order'`.
- ICE servers: without TURN, calls work on the same network only.
- Optional colours: `callTheme: CallTheme(...)`.

Contact photos, once in `main()` before `runApp`:

```dart
CallPhotoCheck.headersResolver = (url) => isOwnHost(url) ? authHeaders() : null;
CallPhotoCheck.urlResolver = resolveImageUrl; // "uploads/x.png" -> full URL
CallPhotoCheck.showCallPhotos = true;         // the default; false: initials for everyone
CallPhotoCheck.rejectCodeImages = true;       // a QR code / barcode is not a portrait
```

## 7. Make and end calls

There are three call types: `CallType.audio`, `CallType.video`, and
`CallType.audioVideo`, which starts as a voice call in which either side may
turn its camera on. The camera permission is asked the first time it is turned
on. The third type needs a call server that accepts `voice_video` and the same
package version in both apps. Not supported on web yet.

`startCall` does every check itself (ids, microphone / camera, internet, call
socket) and shows the reason when one fails, so the app only calls it. Do not
start a call with an empty `receiverId` or `callerId`: the package refuses it.
A call answered from the lock screen cannot show a permission prompt, which is
why `initialize` asks for the microphone early.

```dart
Callora.startCall(
  receiverId: otherUuId,
  callerId: myUuId,
  callType: CallType.audio,            // or CallType.video
  receiverName: name,
  receiverImage: imageUrl,             // full URL, optional
);

await Callora.logout();          // on logout: stops VoIP pushes to this phone
```

`ContactAvatar(name: 'Ahmed', imageUrl: url, size: 40)` shows a photo with
initials as the fallback. `Callora.callStatusListener` streams
`incoming / accepted / rejected / ended`; `Callora.socketService.connected`
is a `ValueNotifier<bool>`. Accept, decline and end messages wait for the socket
if it is down and fall back to a short temporary connection, so the other phone
still hears the answer.

---

## 8. What the backend must do

The full contract is `FRONTEND_CALLS.md` (the backend's own file, kept in the
backend repo; it is not part of this package). In short:

| Need | Android | iOS |
|---|---|---|
| Verify the token in the socket handshake (`auth.token`) and take the user from it; refuse with the error `unauthorized` | yes | yes |
| Socket joins with `joinCall { userId }` (the package does this on every connect); it must be the token's user | yes | yes |
| Optional in the call push: `callToken`, a short-lived token that can only decline that call; the package uses it when the app is closed | yes | yes |
| Store the push token from `register-push-token { token, platform: "android", packageName }` for the socket's user, and remove it on `unregister-push-token { token, platform }` | yes | - |
| Call push when a call starts | FCM **data-only**, `priority: high` (only when the receiver is offline) | APNs **VoIP** push to the stored token, with the stored topic |
| Fields in every push: `callId`, `callerId`, `receiverId`, `callerName`, `callType`, `createdAt` (ISO), optional `callerImage`; all values strings | yes | yes |
| Store the VoIP token from `register-voip-token { userId, token, platform, bundleId, topic }` (one per account; the last phone wins) and remove it on `unregister-voip-token` | - | yes |
| APNs: `apns-topic` = the stored `<bundle id>.voip`, `apns-push-type: voip`, priority 10; production server first, sandbox on `BadDeviceToken` | - | yes |
| Store the app state from `app-state { state: "foreground" \| "background" }`; do **not** send the VoIP push while the app is `foreground` (the socket rings it; this removes the fake "Call" banner) | - | yes |
| Send the stop push only while the call is ringing, only if the new-call push was sent, once per call. After the user answered, the end arrives as `callEnded` over the socket | yes | yes |
| Relay `accept-call`, `make-answer`, `ice-candidate` and `end-call` from a backgrounded iPhone as usual (the package answers without a screen) | - | yes |
| On `end-call` while ringing: mark ended, emit `callEnded` (`reason: cancelled`) and send the stop push (`callStatus: call_cancelled`, same `callId`) | yes (FCM data push) | yes (VoIP push) |
| On ring timeout (30 s): emit `callMissed` and send the stop push | yes | yes |
| Reject `accept-call` for a call that is not ringing (`callEnded`, `reason: not_ringing`); never ring again for an ended or answered call | yes | yes |
| Same account on several phones: ring all, then `callEnded` with `reason: "answered_elsewhere"` to the others | yes | yes |
| `userDisconnected` to the other side when a user drops during a call (the call ends after 10 s) | yes | yes |

What the package sends: `register-push-token` and `unregister-push-token`
(Android), `start-call`, `accept-call { callId }`,
`reject-call { callerId, receiverId, callId }`,
`end-call { callerId, receiverId, callId }` (`callId` may be empty before
`getRoomId`), `joinCall`, `register-voip-token`, `unregister-voip-token`,
`app-state { state }` (iOS).

The app ignores a ring whose `createdAt` is more than 40 s old. A call that was
already over when it is answered (`not_ringing`, `answered_elsewhere`,
`cancelled`, `missed`, `rejected`, `failed`) closes at once and sends nothing.
While the other side is disconnected the voice call screen shows "Reconnecting…".

`Callora.rejectCall(callId:, callerId:, receiverId:)` needs all three ids,
like the `reject-call` the package sends itself.

Call lifecycle and server timers: `ringing -> answered -> ended`, or
`ringing -> cancelled | missed | rejected`. A call that left "ringing" can never
be accepted again. The server ends a ring after 30 s (`callMissed`), a call
whose caller app was killed while ringing after 10 s, and an ongoing call whose
other side stays disconnected for 10 s.

Known limits (backend behaviour, not fixable in the app):
- One VoIP token per account: with the same account on several iPhones, only the
  last one that registered rings in the background. With the app open every
  phone rings and the others get `callEnded` (`answered_elsewhere`).
- Android in the background has no "answered elsewhere" push: the other phones
  stop ringing at the 30 s timeout.
- If the caller cancels before the call is saved, the receiver gets nothing at all.
- A new call from the same caller to the same person replaces the old one.
- A VoIP push for an old account can still show one fake "Call" flash after
  logout (iOS requires a reported call); the backend must drop the token on
  `unregister-voip-token`, and when another user registers the same token.
- `activeCall` is only logged; an ongoing call is not resumed after a reconnect.

## 9. Test checklist

1. Console shows `[calling] socket CONNECTED`, later `socket check: OK`, and
   `[calling] ICE servers (...): stun=N turn=N` with `turn` greater than 0.
2. Microphone permission is already granted before the first call.
3. App open: the other user calls, the Flutter call screen rings, accept, talk, hang up.
4. App in the background, locked and force-quit: it still rings (iOS needs the VoIP push).
5. Caller cancels while ringing: the other phone stops at once, in every app state.
6. Accept after the caller cancelled does not connect and the screen closes.
7. Accepting does not close the call (one call screen, one `accept-call`).
8. Logout, then call that user: no ring on that phone.
9. Test both directions and both platform pairs (Android calling iPhone, and the reverse).
10. Decline from the ring screen: the caller's phone stops ringing.
11. Start a call with no internet, with the microphone denied, and with the
    socket down: each shows its own message and no call starts.
12. Drop the network in the middle of a call: the caller retries up to 2 times,
    then shows the error with Retry.
13. iPhone closed, tap **Accept** on the native call screen: the caller stops
    ringing at once and (voice call) both people hear each other before the app
    is opened; opening the app shows the running call.
14. iPhone closed, tap Accept, then **End** on the native page: the caller's
    call ends. Cancel on the caller after Accept: the native call ends and the
    app shows no frozen screen.
15. App open, a call comes in and ends: no fake "Call" banner appears.
16. Logout (also by a 403), then call that account: the phone does not ring.

## 10. Troubleshooting

| Problem | Cause |
|---|---|
| Nothing rings with the app closed (Android) | The FCM message has a `notification` block, or battery optimisation / no Autostart kills the app |
| Nothing rings with the app closed (iOS) | The server sends no APNs VoIP push, or sends it with the wrong topic (must be `<bundle id>.voip` of this app) or to the wrong Apple server (sandbox for Xcode builds, production for TestFlight). Ask for Apple's response: `BadDeviceToken`, `DeviceTokenNotForTopic`, `TopicDisallowed` |
| Accept does nothing after the app was closed | The background handler lacks `DartPluginRegistrant.ensureInitialized()` |
| Other phone keeps ringing after cancel | The server does not emit `callEnded` or send the cancel push, or (Android, app in the background) the app's FCM handler does not read `callStatus` (`Callora.isCallEndedPush`) |
| Accept opens the call and it closes at once | A second `accept-call` for the same call (answered `not_ringing`), a `callEnded` from the other side, or microphone permission not granted. Read the `[calling]` lines: the first one that ends the call is the cause |
| First call fails when answered from the lock screen | The microphone was denied or never allowed: `initialize` asks once, so check the phone's app settings |
| The caller stays on "Calling…" after the other side accepted | `<- server "callAccepted"` never arrived: check the other app's `-> app emits "accept-call"` |
| Caller does not see accept / decline | The socket was down; read the `[calling] ->` lines in the console |
| No sound or call drops across networks | No TURN servers: check `iceServersUrl` / `iceServersHeaders` and the console line `ICE servers (...)` (`turn=0` means none) |
| A message "call setup failed" / "could not reach the call server" shows | The ICE request failed (wrong URL or expired token), or the call socket is down: see `[calling]` lines |
| Starting a call shows nothing | An empty `receiverId` / `callerId`, or `initialize` was never called; read `startCall aborted:` in the console |
| After a network change there is no sound and the picture is frozen | ICE did not restart or the socket did not rejoin the call room. Look for `ICE Connection State`, `Scheduling retry` and `socket is back: joining the call room again` in the console; the backend must relay `make-offer` / `make-answer` again for the same `callId` |
| `socket check: NOT connected` | Wrong `socketServerUrl`, or the server is down |
| New icons, images or native screens do not show | The app was only hot reloaded: stop it and run again (assets, native code and the call branding set at startup need a full build) |
| No `[calling]` lines in the console | Run from Xcode or `flutter run` and filter on `[calling]`; every message sent and received is logged, plus who ended a call |
| A fake "Call" / "<App> Audio ended" screen shows next to or after a call (iOS) | A VoIP push arrived with nothing to ring (duplicate of the shown call, or a late stop push). Check the backend skips the new-call push while `app-state` is `foreground`, and sends the stop push only while ringing. The console line `Received VoIP Push` shows which |
| After Accept on the native screen the caller keeps ringing, or there is no sound (iOS) | The call was answered while the app was in the background. Look for `[calling] answered on the native screen: accept-call` and `audio connection opened without the screen`. `headless audio failed` means the screen does it when the app opens. The microphone must already be allowed |
| A signed-out user still gets a call (iOS) | The backend still has the VoIP token (`unregister-voip-token` was not sent or not handled), or the token was not removed from the old account when a new user registered it |
| iOS banner says `<App name> Audio...` | iOS builds this text from the app display name |

---

## 11. What is in the package

One small file per job, so each can be read and changed alone.

- `lib/src/callora.dart`: the public facade (`initialize`, `startCall`,
  `handlePush`, `logout`). It wires the small classes below together.
- `lib/src/services/`: single-purpose classes with their dependencies passed in
  (testable without a phone):
  `call_preflight.dart` (ids, permissions, internet, socket before a call),
  `call_push_handler.dart` (a push rings or stops a ring),
  `ice_servers_resolver.dart` (STUN / TURN list, public STUN fallback),
  `ice_servers_loader.dart` (the HTTP request and its cache),
  `voip_token_registrar.dart` (iOS VoIP token),
  `app_state_reporter.dart` (iOS: tells the server the app is open or not),
  `call_permissions.dart`, `call_network.dart`, `call_toast.dart`,
  `call_messages.dart` (the package's own texts, Arabic and English),
  `call_media_controls.dart` (mute, camera, speaker, release stream / renderers),
  `peer_session.dart` (the WebRTC side of a call: connection, media, renderers,
  offer / answer, ICE; used by both call screens),
  `socket_listener_group.dart` (a screen's socket listeners, removed together),
  `incoming_call_listener.dart` (what each server call event does),
  `call_signals.dart` (`end-call`, `reject-call`, `accept-call`, `joinCallRoom`:
  every payload built in one place), `ringtone_controller.dart` (ring, restart,
  stop), `call_app_info.dart` (app name, accent, font, language; builds the
  branding), `outgoing_call_opener.dart` (`start-call` + the Calling screen),
  `lock_screen_permission.dart` (the Android "display over other apps" prompt),
  `call_starter.dart` (check, then start an outgoing call), `pending_signals.dart`
  (offer / answer / ICE that arrive before the screen is ready), `web_media.dart`
  (microphone and camera for the web call).
- `lib/src/models/`: shared data: `CallPayload` (a call as sent by the server
  or a push), `CallEndReason` (why a call ended), `CallBranding`, `CallLabels`
  `CallTheme`.
- `lib/src/mixins/`: `CallTeardown` (leave the call, leave at once, clean up),
  `LocalMediaState` (mic / camera / speaker flags and buttons),
  `CallDurationTimer` (call time), `PeerAwayIndicator`
  ("Reconnecting…") and `ConnectionRetry` (30 s wait, up to 2 retries, the
  error and Retry button, ICE / peer state; caller only).
- `lib/src/storage/`: `CallBrandingStore` (app name, logo, accent for the
  closed-app ring) and `CallRingLog` (a call never rings twice). `CallSessionStore`
  keeps the session, language and flags and forwards to them.
- `lib/src/utils/`: `call_log.dart` (the `[calling]` console line),
  `call_format.dart` (`mm:ss`) and `call_age.dart` (is a ring too old).
- Enums: `CallEndReason`, `CallPreflightResult`, `CallOrbitBadge`. The Arabic words
  are in `models/call_labels_arabic.dart`.
- Every folder has a barrel file that only exports (`services/services.dart`,
  `models/models.dart`, `mixins/mixins.dart`, `utils/utils.dart`,
  `native_call/native_call.dart`, `widgets/video_call/video_call.dart`,
  `widgets/caller_web/caller_web.dart`, `widgets/call_ui.dart`).
- `lib/src/widgets/call_ui/`: the call screens, one widget per file:
  `incoming_call_view`, `outgoing_call_view`, `active_call_view`,
  `ended_call_view`, built from `call_header`, `call_avatar`,
  `call_profile_section`, `call_status_text`, `call_duration_chip`,
  `call_voice_bars`, `call_dock`, `call_control`, `call_action_button`,
  `call_backdrop`, `call_palette`, `call_colors`, `call_orbit_badge`,
  `call_text_utils`; the avatar is `call_avatar` with `avatar_monogram`,
  `avatar_photo`, `orbit_ring`, `orbit_status_badge`, `connecting_pearl`,
  `voice_capsule`. `widgets/call_ui.dart` re-exports them all.
  `video_call_view.dart` is the video call, assembled from the widgets in
  `widgets/video_call/` (`remote_video_layer`, `video_edge_fades`,
  `video_call_title`, `video_small_preview`, `video_swap`, `local_video_layer`,
  `video_flip_button`, `draggable_self_view`,
  `video_controls_dock`, `video_bar_button`, `video_call_failed_view`),
  `caller_web_screen.dart` from `widgets/caller_web/`,
  `call_logo_mark.dart` the built-in mark.
- `lib/src/voice_activity.dart`: reads WebRTC audio levels to show who is talking.
- `lib/src/native_call/`: the phone's own call screens, one job per file:
  `calling_kit_service` (Android ring), `call_handler` (iOS CallKit),
  `call_events` (Accept / Decline events, recover an accepted call),
  `early_answer` (iOS: answers a call from the native screen without the call
  screen: `accept-call`, voice audio connection, kept offer / `callEnded`),
  `native_call_actions` (end / look up native calls), `incoming_dedupe` (a call
  never rings twice), `call_event_data`, `receiver_route` (the one place that
  builds the receiver's call screen route, used by the in-app ring screen and by
  the phone's Accept button). `handle_incoming_call_notification.dart`
  re-exports them.
- `lib/src/socket_service.dart`, `call_session_store.dart`, `active_call.dart`:
  the socket and the saved session / branding used while the app is closed.
- `lib/src/screens/`: the caller and receiver call screens. They keep the
  buttons, timers, retry rules and navigation, and hand the WebRTC work to
  `PeerSession`. `widgets/` next to each holds its audio / video / ended views.
- `android/`, `ios/`: the native incoming-call page (layout, drawables, the
  built-in `ic_call_logo.xml`) and CallKit / PushKit code.
- `assets/sounds/callora_ring.mp3` and `callora_ringback.mp3` (the Flutter side),
  `android/src/main/res/raw/callora_ringtone.mp3` and `callora_missed.wav` (the
  native side). There are no icon assets: all icons are vectors.

## 12. Version history

- **3.0.0** (breaking): `CallRole` and the `role` parameter of `initialize` and
  `forLanguage` are removed. An app that used them
  sets its own words with `labelsProvider` and `CallLabels.copyWith(...)`. Unused
  files and Android resources removed.

- **Unreleased** (design round): flat light or dark call screens in the app's
  accent (blue when none is set), the user's photo with an accent ring, buttons
  with their names under them, video screens with a title pill and a camera-off
  state, a failed-video screen with Retry, a lock-screen question as a bottom
  sheet, and an Open settings button when the microphone is refused. The package
  ships its own ringtone, caller tone and missed-call sound (the two old sound
  files are gone; an app replaces the ringtone with a `callora_ringtone` file in
  its `res/raw`). New labels `cameraOff` and `openSettings`; `CallPalette.caller`
  and `.receiver` take an optional `brightness`. `CallLogoMark` is gone: the
  default logo is an accent square with a handset.

- **2.4.5**: iOS, a call answered on the phone's own call screen with the app
  closed now works without opening the app: `accept-call` is sent at once, a
  voice call connects its audio in the background and the call screen takes it
  over later, End on the native page ends the call, and a cancel that arrives
  first closes the screen instead of freezing it. The package sends `app-state`
  so the backend skips the VoIP push while the app is open, a duplicate VoIP push
  no longer shows a fake "Call" banner, a VoIP push does not ring after logout,
  and `unregister-voip-token` is sent over a short connection when the socket is
  down. The wait for the call screen after a cold start is 30 s.

- **2.4.4**: on the video call, tap the small picture to swap the two: your own
  camera becomes the big picture and the other person goes in the small box (its
  flip-camera button moves to the top); tap the small box again to swap back.
- **2.4.3**: a video call whose other side sends no video (camera off, no
  camera, or no camera permission) stays on the video screen with the other
  person's avatar and the running time, instead of "Connecting video" forever;
  a phone that cannot open its camera joins with sound only instead of closing
  the call; the camera permission is asked but no longer blocks a video call
  (the microphone still does).
- **2.4.2**: a call now recovers after a network change (Wi-Fi to mobile data,
  or a lost signal): the caller restarts ICE (a new offer that looks for a new
  network path), up to 10 tries 3 s apart with "Reconnecting…" over the call
  instead of the error screen; after the socket reconnects each phone joins the
  call room again (the server forgets it with the old connection).
- **2.4.1**: the video call shows a speaker button and starts on the
  loudspeaker; when the other person turns their camera off their avatar shows
  instead of a black picture (a small `camera:on` / `camera:off` message over a
  WebRTC data channel, no backend change); your own preview disappears while
  your camera is off.
- **2.4.0**: the app keeps only `initialize`, `startCall`, `handlePush` and
  `logout`. The package now asks for the microphone / camera, checks ids,
  internet and the call socket, loads and caches the ICE servers from
  `iceServersUrl`, shows its own messages, reads the language and app name
  itself, and handles call pushes (`Callora.handlePush`, replacing the
  app's `IncomingCallNotification`). `startCall` now returns a `Future`. New
  `initialize` parameters: `role`, `appName`, `accentColor`, `fontFamily`,
  `iceServersUrl`, `iceServersHeaders`. New dependencies: `permission_handler`,
  `package_info_plus`. The native incoming page matches the Flutter screen.
- **2.3.0**: `rejectCall` now sends `callerId`, `receiverId` and `callId`
  (breaking: two new required parameters); new call design (warm background, glass dock, round buttons,
  brand-colored initials avatar with pulsing rings and a live voice-wave badge,
  draggable video self view); built-in call mark as the default logo (no
  logo file needed); follows the new backend call contract: full `reject-call`
  payload, `bundleId` and `topic` with the VoIP token, dead calls close at once,
  "Reconnecting…" on `userDisconnected`, `callEnded` handled while calling;
  fixes a second `accept-call` that ended the call; microphone check before
  calls; `[calling]` console logging of every message and of who ends a call;
  the 3D icon PNGs were removed.

- **2.2.0**: `CallBranding` (app name, subtitle, accent, font; logo optional) and
  `CallRole`; call screens rebuilt to the Figma design; closed-app ring shows
  the real app name, role and prompt; app-open calls ring on the Flutter
  screen; no "display over other apps" prompt; accept / decline / end messages
  survive a dropped socket; keypad and old web icons removed.
- **2.1.0**: fixes for a call showing twice, accept / decline with the app
  terminated (`recoverAcceptedCall`, `SocketService.sendOnce`), and
  `CallSessionStore`.
- **2.0.0**: breaking cleanup of the earlier API.

## Support

Contact Ahmed Alam, hello@calloralabs.com.de. Account and keys: https://console.calloralabs.com.de
