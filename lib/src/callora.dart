import 'services/call_signals.dart';
import 'dart:async';
import 'dart:io';
import 'package:package_info_plus/package_info_plus.dart';
import 'services/push_token_registrar.dart';
import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_webrtc/flutter_webrtc.dart';
import 'package:permission_handler/permission_handler.dart'
    show openAppSettings;

import '../callora.dart';

import 'services/call_app_info.dart';
import 'services/call_starter.dart';
import 'services/call_network.dart';
import 'services/incoming_call_listener.dart';
import 'services/call_messages.dart';
import 'services/call_permissions.dart';
import 'services/call_preflight.dart';
import 'services/call_push_handler.dart';
import 'services/call_toast.dart';
import 'services/ice_servers_loader.dart';
import 'services/lock_screen_permission.dart';
import 'services/outgoing_call_opener.dart';
import 'services/ice_servers_resolver.dart';
import 'services/app_state_reporter.dart';
import 'services/voip_token_registrar.dart';
import 'call_session_store.dart';
import 'handle_incoming_call_notification.dart';
import 'notification_permission.dart';

/// This class acts as the main interface for the calling functionality.
/// It provides methods to initialize the connection, start a call, accept/reject calls, etc.
class Callora {
  static SocketService socketService = SocketService();
  static CallTheme? _callTheme;
  static GlobalKey<NavigatorState>? _navigatorKey;

  static GlobalKey<NavigatorState>? get navigatorKey => _navigatorKey;

  static bool Function()? _canShowCallScreen;

  /// Whether a call screen can be opened now. False while the app is on a page
  /// it is about to replace (a splash screen), which would remove the call
  /// screen along with it.
  static bool get canShowCallScreen => _canShowCallScreen?.call() ?? true;

  /// The theme given to [initialize], for screens opened from a notification.
  static CallTheme? get callTheme => _callTheme;

  /// Active app branding given to [initialize] or [updateBranding].
  static CallBranding get branding => CallBranding.current;

  /// Updates [CallBranding.current] and saves its serializable fields to
  /// [CallSessionStore] so closed-app native rings use the latest app name and
  /// logo URL/asset (for example once `PackageInfo` finishes loading).
  static Future<void> updateBranding(CallBranding branding) async {
    CallBranding.current = branding;
    await CallSessionStore.saveBranding(
      appName: branding.appName,
      logoUrl: branding.logoUrl,
      logoAsset: branding.logoAsset,
      subtitle: branding.subtitle,
      accentColorValue: branding.accentColor?.toARGB32(),
    );
  }

  static IceServersResolver _ice = const IceServersResolver();

  static void Function(String message)? _onCallError;

  /// The built-in way to show a failure. When the microphone is refused the
  /// message comes with a button that opens the app's settings.
  static void _showError(String message) {
    final refused = message == CallMessages.permissionDenied('en') ||
        message == CallMessages.permissionDenied('ar');
    CallToast.show(
      _navigatorKey,
      message,
      action: refused
          ? CallToastAction(
              label: CallLabels.current.openSettings,
              onTap: () => unawaited(openAppSettings()),
            )
          : null,
    );
  }

  /// Reports a call failure to the host app (for example to show a toast).
  /// Never throws.
  static void reportError(String message) {
    try {
      _onCallError?.call(message);
    } catch (e) {
      debugPrint('onCallError handler failed: $e');
    }
  }

  /// Reports why the microphone / camera of a call could not be opened. A
  /// refused microphone gets the clear message with "Open settings", also for
  /// the person who answered.
  static Future<void> reportMediaError(Object error) async {
    reportError(await CallPermissions.hasMicrophone()
        ? 'Failed to initialize call: $error'
        : CallMessages.permissionDenied(_currentLanguage()));
  }

  /// ICE (STUN/TURN) servers for a new peer connection. Uses the provider given
  /// to [initialize]; on failure or when none is set, falls back to public STUN
  /// (works on the same network only).
  static Future<List<Map<String, dynamic>>> resolveIceServers() =>
      _ice.resolve();

  // static Stream<CallEvent?> get onEvent =>
  //     _eventChannel.receiveBroadcastStream().map(_receiveCallEvent);
  /// StreamController to notify about call status changes.
  static StreamController<CallStatus> callStatusController =
      StreamController<CallStatus>.broadcast(onListen: () {
    debugPrint("callStatusController onListen");
    // callStatusController.add(CallStatus.incoming);
  }, onCancel: () {
    debugPrint("callStatusController onCancel");
    callStatusController.close();
  });

  /// A stream that developers can listen to for call status updates.
  static Stream<CallStatus> get callStatusListener =>
      callStatusController.stream;

  /// Initialize the calling service with the server URL and the current user ID.
  /// This sets up the socket connection and stores the navigatorKey for later use.
  static void initialize({
    required String socketServerUrl,
    required String currentUserId,
    required GlobalKey<NavigatorState> navigatorKey,
    CallTheme? callTheme,
    CallBranding? branding,
    Future<List<Map<String, dynamic>>> Function()? iceServersProvider,
    void Function(String message)? onCallError,
    CallLabels Function()? labelsProvider,

    /// See [Callora.canShowCallScreen]. Give it when `initialize` runs
    /// before the app has reached its first lasting page.
    bool Function()? canShowCallScreen,

    /// App name, accent colour and font for the call screens. The app name is
    /// refreshed from the platform (`PackageInfo`) once it is known.
    String? appName,
    Color? accentColor,
    String? fontFamily,

    /// The app's ICE-servers endpoint (full URL). The package calls it, keeps
    /// the STUN/TURN list in memory and renews it. [iceServersHeaders] gives
    /// the request headers (usually the `Authorization` token).
    String? iceServersUrl,
    Future<Map<String, String>> Function()? iceServersHeaders,

    /// The signed-in user's call token from your server. The call server
    /// requires it for the connection. It is asked again on every connection,
    /// so return a renewed one when the old one is about to expire. When
    /// [iceServersHeaders] is not given it also signs the ICE request.
    Future<String?> Function()? tokenProvider,

    /// Android: this phone's push token, so the call server can ring the app
    /// while it is closed. With Firebase:
    /// `() => FirebaseMessaging.instance.getToken()`. Also pass new tokens to
    /// [updatePushToken].
    Future<String?> Function()? pushTokenProvider,

    /// `'ar'` or `'en'` to fix the language of the calls, whatever the phone
    /// is set to: the call screens, the messages and the ring notification.
    String? languageCode,

    /// Ask for the notification permission here. Turn it off when the app
    /// already asks (a second request can show the prompt twice).
    bool askNotificationPermission = true,
  }) async {
    _navigatorKey ??= navigatorKey;
    if (canShowCallScreen != null) _canShowCallScreen = canShowCallScreen;
    _app.configure(
      appName: appName,
      accentColor: accentColor,
      fontFamily: fontFamily,
      branding: branding,
      languageCode: languageCode,
      // No language or labels from the app: the package's own words follow the
      // phone's language (Arabic phone, Arabic words).
      followDevice: languageCode == null && labelsProvider == null,
    );
    final savedLanguage = languageCode ?? _currentLanguage();
    if (savedLanguage != null) {
      unawaited(CallSessionStore.saveLanguage(savedLanguage));
    }
    _onCallError = onCallError ?? _showError;
    if (branding == null &&
        (appName != null || accentColor != null || fontFamily != null)) {
      branding = _app.buildBranding();
    }
    // The package's own words, in the app's language or else the phone's.
    if (labelsProvider == null && (_app.followDevice || languageCode != null)) {
      labelsProvider =
          () => CallLabels.forLanguage(_currentLanguage(), appName: _app.name);
    }
    if (labelsProvider != null) CallLabels.provider = labelsProvider;
    if (iceServersUrl != null && iceServersProvider == null) {
      _iceLoader = IceServersLoader(
        url: iceServersUrl,
        headers: iceServersHeaders ??
            (tokenProvider == null ? null : () => _bearer(tokenProvider)),
      );
      iceServersProvider = _loadIceServers;
      // Fetched now, not when a call is answered: the answer waits for them,
      // and on a phone woken by a push that was seconds of silence. A failure
      // is left to the call, which asks again and reports it.
      _iceLoader!.get().ignore();
    }
    if (branding != null) CallBranding.current = branding;
    CallAppInfo.saveForClosedApp(branding);
    _ice = IceServersResolver(provider: iceServersProvider);
    // Before the socket is reused or made: both read it from here.
    socketService.tokenProvider = tokenProvider;
    _pushTokenProvider = pushTokenProvider;
    // Called again for the same user (the app starts calling at launch, then
    // again on its home page): keep the socket. A new one would drop the call
    // being answered on it, and the listeners are already attached.
    if (socketService.isOpenFor(
        serverUrl: socketServerUrl, userId: currentUserId)) {
      _callTheme = callTheme;
      socketService.reconnectIfDown();
      _registerPushToken();
      if (!kIsWeb && Platform.isAndroid) await recoverAcceptedCall();
      return;
    }
    // Saved first: saving a new user removes the old user's token, which must
    // not happen after the new connection has saved its own.
    await CallSessionStore.save(
        serverUrl: socketServerUrl, userId: currentUserId);
    await socketService.init(serverUrl: socketServerUrl, userId: currentUserId);
    _callTheme = callTheme;
    if (!kIsWeb) {
      CallHandler.initialize();

      if (askNotificationPermission) requestNotificationPermission();
      if (Platform.isAndroid) {
        setupCallEvents();
        // A call accepted on the native screen while the app was terminated.
        // Awaited before the socket listeners below exist: the server sends
        // that call again on connect, and it must already count as answered
        // or the in-app "Ringing" screen opens over the accepted call.
        await recoverAcceptedCall();
      }
    }

    IncomingCallListener(
      socket: socketService,
      navigatorKey: () => _navigatorKey,
      callTheme: () => _callTheme,
      onStatus: (status) => callStatusController.add(status),
      isOutgoingCancelled: () => outgoingCallCancelled,
      emit: _emit,
      canShowScreen: () => Callora.canShowCallScreen,
    ).start();
    if (!kIsWeb) {
      // Ask now, not in the middle of the first call: a call answered from
      // the lock screen cannot show a permission prompt.
      unawaited(CallPermissions.askMicrophoneOnce());
      unawaited(_refreshAppName());
    }
    _registerPushToken();
    if (!kIsWeb && Platform.isIOS) {
      // The server rings a locked or closed iPhone with a VoIP push, which it
      // can only send once it has this token.
      socketService.onPersistentMessage(
          'connect', (_) => unawaited(_voip.send()));
      unawaited(_voip.register(currentUserId));
      // Tell the server the app is open, so it does not send a VoIP push for
      // a call the socket already rings (that push shows a fake "Call" banner).
      _appState.start();
      _appState.send();
      _removeAppStateListener?.call();
      _removeAppStateListener =
          socketService.addConnectListener(_appState.send);
    }
    if (kIsWeb) {
      // ignore: unused_local_variable
      final stream = await navigator.mediaDevices.getUserMedia({
        'audio': true,
        'video': true,
      });
      // AntMediaFlutter.requestPermissions();
    }
  }

  static final CallAppInfo _app = CallAppInfo();
  static IceServersLoader? _iceLoader;

  static String? _currentLanguage() => _app.language(_navigatorKey);

  /// Uses the app's real name from the platform once it is known.
  static Future<void> _refreshAppName() async {
    final branding = await _app.brandingWithPlatformName();
    if (branding != null) await updateBranding(branding);
  }

  /// Call from `FirebaseMessaging.instance.onTokenRefresh`.
  static Future<void> updatePushToken(String token) async {
    if (kIsWeb || !Platform.isAndroid || _pushTokenProvider == null) return;
    await _pushToken.update(token);
  }

  static Future<String?> Function()? _pushTokenProvider;
  static void Function()? _removePushConnectListener;
  static final PushTokenRegistrar _pushToken = PushTokenRegistrar(
    emit: _emit,
    packageName: () async => (await PackageInfo.fromPlatform()).packageName,
  );

  static void _registerPushToken() {
    final provider = _pushTokenProvider;
    if (kIsWeb || !Platform.isAndroid || provider == null) return;
    _removePushConnectListener?.call();
    _removePushConnectListener =
        socketService.addConnectListener(() => unawaited(_pushToken.send()));
    unawaited(_pushToken.start(provider));
  }

  static Future<Map<String, String>> _bearer(
      Future<String?> Function() tokenProvider) async {
    final token = await tokenProvider();
    return {if (token != null) 'Authorization': 'Bearer $token'};
  }

  static Future<List<Map<String, dynamic>>> _loadIceServers() async {
    try {
      return await _iceLoader!.get();
    } catch (e) {
      debugPrint('[calling] failed to load ICE servers: $e');
      reportError(CallMessages.iceFailed(_currentLanguage()));
      rethrow; // the caller falls back to public STUN
    }
  }

  static void showIncomingCallNotification(
      {required Map<String, dynamic> notificationData}) {
    if (isCallOver(notificationData['callId'])) {
      debugPrint('[calling] ignoring ring for an ended call');
      return;
    }
    if (Platform.isIOS) {
      // On iOS, use CallHandler to show the native CallKit incoming call UI.
      if (isDuplicateIncoming('callkit', notificationData['callId'])) return;
      unawaited(CallSessionStore.markRang(notificationData['callId']));
      CallHandler.showIncomingCall(notificationData: notificationData);
    } else {
      // On Android (and other platforms), use CallingKitService (FlutterCallkitIncoming).
      CallingKitService.showCallkitIncoming(notificationData);
    }
  }

  /// Whether a push [data] reports an ended call instead of a new one.
  static bool isCallEndedPush(Map<String, dynamic> data) =>
      CallPayload.isEndedPush(data);

  static final CallPushHandler _push = CallPushHandler(
    hasSession: hasSession,
    showRing: (data) => showIncomingCallNotification(notificationData: data),
    endRing: endIncomingCall,
  );

  /// Handles a push (FCM `message.data`). Returns `true` when it was a call and
  /// has been handled: it rings, or stops the ring when the push says the call
  /// ended. After logout it is still "handled" but nothing is shown. Call it
  /// first from the foreground and the background push handlers.
  static Future<bool> handlePush(Map<String, dynamic> data) =>
      _push.handle(data);

  /// The caller cancelled (or the call otherwise ended) before it was answered:
  /// stops the ringtone, notification and ring screen. Use it for a push that
  /// reports a cancelled call; the socket events do the same while connected.
  static Future<void> endIncomingCall(dynamic callId) =>
      endRingingNativeCalls(callId);

  /// Start a call with a specific receiver.
  /// This emits an event to the server indicating that we want to start a call.
  /// True once the user cancelled (or timed out) the last outgoing call and
  /// until the next one starts.
  static bool outgoingCallCancelled = false;

  static final CallPreflight _preflight = CallPreflight(
    ensurePermissions: CallPermissions.ensure,
    hasInternet: CallNetwork.hasInternet,
    waitForSocket: () {
      socketService.reconnectIfDown();
      return CallNetwork.waitFor(socketService.connected);
    },
  );

  static final CallStarter _starter = CallStarter(
    preflight: _preflight,
    opener: _opener,
    reportError: reportError,
    language: _currentLanguage,
    onStarting: () => outgoingCallCancelled = false,
  );

  /// Checks everything a call needs (ids, microphone / camera, internet, call
  /// socket) and shows the reason itself when one is missing. Only then does it
  /// send `start-call` and open the call screen.
  static Future<void> startCall(
          {required String receiverId,
          required String callerId,
          required CallType callType,
          required String receiverName,
          String? receiverImage,
          CallBranding? branding}) =>
      _starter.start(
        receiverId: receiverId,
        callerId: callerId,
        callType: callType,
        receiverName: receiverName,
        receiverImage: receiverImage,
        branding: branding,
      );

  static final OutgoingCallOpener _opener = OutgoingCallOpener(
    navigatorKey: () => _navigatorKey,
    callTheme: () => _callTheme,
    emit: _emit,
  );

  /// Accept an incoming call.
  /// This tells the server that we've accepted the call.
  void acceptCall({required String callId}) {
    CallSignals.acceptCall(callId);
  }

  /// Reject an incoming call.
  /// This tells the server that we've rejected the call. The server needs all
  /// three ids (`callerId`, `receiverId`, `callId`).
  void rejectCall({
    required String callId,
    required String callerId,
    required String receiverId,
  }) {
    CallSignals.rejectCall(
        callerId: callerId, receiverId: receiverId, callId: callId);
  }

  /// Listen for incoming call notifications or other events.
  /// This provides a convenient method to listen specifically for 'incomingCall'.
  void onIncomingCall(Function(dynamic) callback) {
    // Use 'incomingCall' event name for consistency with other parts of the code.
    socketService.onMessage('incomingCall', callback);
  }

  /// Disconnect from the server and clean up resources.
  void disconnect() {
    socketService.disconnect();
    callStatusController.close();
  }

  /// Ends this device's calling session for the signed-in user (logout):
  /// leaves the socket, so no `incomingCall` event arrives any more, and
  /// forgets the saved session. Call [initialize] again after the next login.
  static Future<void> logout() async {
    // Read before the session is cleared: needed if the socket is down.
    final session = await CallSessionStore.load();
    final savedToken = await CallSessionStore.loadToken();
    if (!kIsWeb && Platform.isAndroid) {
      _removePushConnectListener?.call();
      _removePushConnectListener = null;
      _pushTokenProvider = null;
      final removed =
          await _pushToken.stop(connected: socketService.isConnected);
      // Offline: or this phone would keep ringing for the signed-out user.
      if (!removed && session != null) {
        await SocketService.sendOnce(
          serverUrl: session.serverUrl,
          userId: session.userId,
          event: 'unregister-push-token',
          data: _pushToken.lastRemoval,
          token: savedToken,
        );
      }
    }
    if (!kIsWeb && Platform.isIOS) {
      _appState.stop();
      _removeAppStateListener?.call();
      _removeAppStateListener = null;
      final sent = await _voip.unregister(connected: socketService.isConnected);
      // No live socket (for example a 403 logout): the server would keep this
      // phone's token and keep ringing it for the old account. Use a short
      // connection, the same way a declined call is sent.
      if (!sent && session != null) {
        await SocketService.sendOnce(
          serverUrl: session.serverUrl,
          userId: session.userId,
          event: 'unregister-voip-token',
          data: _voip.lastUnregister,
          token: savedToken,
        );
      }
    }
    _iceLoader?.clear();
    socketService.tokenProvider = null;
    socketService.disconnect();
    await CallSessionStore.clear();
  }

  /// Android only. Explains, once, why the app wants "display over other
  /// apps" and opens that system setting. Without it, Huawei / Xiaomi phones
  /// show an incoming call only as a small notification when locked, instead
  /// of the full-screen call page. Does nothing when already allowed, when the
  /// user was asked before, or when there is no screen to ask on.
  static Future<void> askForLockScreenCalls({
    Color accent = const Color(0xFF2F5BEA),
  }) async {
    await LockScreenPermission.ask(_navigatorKey, accent: accent);
  }

  static final VoipTokenRegistrar _voip = VoipTokenRegistrar(emit: _emit);
  static void Function()? _removeAppStateListener;
  static final AppStateReporter _appState = AppStateReporter(emit: _emit);

  /// Whether a user is signed in for calls on this device. Pushes for calls
  /// should be ignored when this is false.
  static Future<bool> hasSession() async =>
      await CallSessionStore.load() != null;

  /// A helper method to emit events to the server.
  static void _emit(String event, dynamic data) =>
      socketService.emitMessage(event, data);

  /// A helper method to stop listening for specific events from the server.
  // ignore: unused_element
  static void _off(String event, [Function(dynamic)? callback]) =>
      socketService.offMessage(event, callback);
}
