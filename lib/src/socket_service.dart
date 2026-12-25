import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:socket_io_client/socket_io_client.dart' as IO;

import 'call_session_store.dart';

///* A service class for handling Socket.io connections and events.
class SocketService {
  IO.Socket? _socket;

  /// The server and user the current socket was opened for.
  ({String serverUrl, String userId})? _session;

  /// Whether a socket for this server and user already exists.
  bool isOpenFor({required String serverUrl, required String userId}) =>
      _socket != null && _session == (serverUrl: serverUrl, userId: userId);

  /// Connects the existing socket again when it is down, keeping every
  /// listener on it.
  void reconnectIfDown() {
    _stopRetrying();
    if (isConnected) return;
    _socket?.connect();
    _watchStuck();
  }

  /// Drops the connection and opens a new one. For when the network changed
  /// under it: the old one looks open for tens of seconds more.
  void restart() {
    final socket = _socket;
    if (socket == null) return;
    debugPrint('[calling] starting the socket over');
    socket.disconnect();
    socket.connect();
    _watchStuck();
  }

  /// How long a connection may take before it is started over.
  @visibleForTesting
  Duration stuckAfter = const Duration(seconds: 6);

  Timer? _stuckTimer;

  /// A phone waking up can leave a connection half open: no answer and no
  /// error until the server's ping times out, about 45 s later, while a call
  /// is waiting. A new connection works at once, so start one over.
  void _watchStuck() {
    if (_socket == null) return;
    _stuckTimer ??= Timer(stuckAfter, () {
      _stuckTimer = null;
      final socket = _socket;
      // A refused token has its own, slower retry.
      if (socket == null || isConnected || _rejections > 0) return;
      debugPrint('[calling] socket still not connected: starting it over');
      socket.disconnect();
      socket.connect();
      final now = DateTime.now();
      if (_pending.any((item) => now.difference(item.at) < _pendingLife)) {
        _watchStuck();
      }
    });
  }

  /// Gives the signed-in user's call token. It is asked again on every
  /// connection, so a renewed token is picked up. Without it the socket sends
  /// no token, which only a server that does not require one accepts.
  Future<String?> Function()? tokenProvider;

  static const _tokenTimeout = Duration(seconds: 8);

  /// The token from [tokenProvider], saved for the moments the app cannot ask
  /// for one. Null without a provider, or when it fails.
  Future<String?> currentToken({Duration timeout = _tokenTimeout}) async {
    final provider = tokenProvider;
    if (provider == null) return null;
    final generation = _generation;
    try {
      final token = await provider().timeout(timeout);
      if (token == null || token.isEmpty) return null;
      // Signed out, or another socket (user), while waiting: not theirs any
      // more. A new provider for the same socket is not that.
      if (tokenProvider == null || generation != _generation) return null;
      await CallSessionStore.saveToken(token);
      return token;
    } catch (e) {
      // Only the kind of error: a message could carry the token.
      debugPrint('[calling] token provider failed: ${e.runtimeType}');
      return null;
    }
  }

  /// A fresh token, or the saved one when the app cannot give one now.
  Future<String?> tokenForOneOff() async =>
      await currentToken() ?? await CallSessionStore.loadToken();

  /// The token for the app's own connection: a fresh one, or the saved one
  /// when the app cannot give one in time (it has just woken up).
  Future<String?> _handshakeToken() async {
    if (tokenProvider == null) return null;
    final saved = await CallSessionStore.loadToken();
    return await currentToken(
          timeout: saved == null ? _tokenTimeout : const Duration(seconds: 3),
        ) ??
        saved;
  }

  /// How long to wait before trying again after the server refused the token.
  /// The socket library does not retry a refused connection by itself.
  @visibleForTesting
  List<Duration> rejectionRetryDelays = const [
    Duration(seconds: 2),
    Duration(seconds: 5),
    Duration(seconds: 15),
    Duration(seconds: 30),
    Duration(seconds: 60),
  ];

  Timer? _retryTimer;
  int _rejections = 0;

  /// Raised each time a socket is closed, so late work for it is dropped.
  int _generation = 0;

  static bool _isRejection(dynamic error) =>
      error is Map && '${error['message']}' == 'unauthorized';

  void _retryAfterRejection(int generation) {
    if (_retryTimer?.isActive ?? false) return;
    final delays = rejectionRetryDelays;
    final delay =
        delays[_rejections < delays.length ? _rejections : delays.length - 1];
    _rejections++;
    _retryTimer = Timer(delay, () {
      if (generation == _generation && !isConnected) _socket?.connect();
    });
  }

  void _stopRetrying() {
    _retryTimer?.cancel();
    _retryTimer = null;
    _rejections = 0;
  }

  /// Listeners that must outlive screens: one per event, re-attached on every
  /// new socket and after [offMessage] clears an event.
  final Map<String, Function(dynamic)> _persistent = {};

  final List<void Function()> _connectListeners = [];

  /// Runs [callback] every time the socket (re)connects, right after it joined
  /// as the user and before waiting messages are sent. Returns a function that
  /// removes it.
  void Function() addConnectListener(void Function() callback) {
    _connectListeners.add(callback);
    return () => _connectListeners.remove(callback);
  }

  /// Initializes the socket connection with the given [serverUrl] and [userId].
  Future<void> init({
    required String serverUrl,
    required String userId,
  }) async {
    // initialize() runs on every home start. A socket left open here keeps
    // its listeners, so each call would be delivered once per leftover socket.
    _closeSocket();
    _session = (serverUrl: serverUrl, userId: userId);
    final generation = _generation;
    _socket = IO.io(serverUrl, <String, dynamic>{
      'transports': ['websocket'],
      'autoConnect': true,
      // Without it the library can return an older connection to the same
      // address, with that connection's token.
      'forceNew': true,
      // A function: called for every connection. It must always answer, or
      // the socket stays half open with no error.
      'auth': (dynamic send) async {
        final token = await _handshakeToken();
        if (generation != _generation) return;
        send(<String, dynamic>{if (token != null) 'token': token});
      },
    });
    if (_socket!.connected || _socket!.active) {
      _socket?.emit('joinCall', {'userId': userId});
    }
    _socket?.connect();

    connected.value = false;
    _socket?.on('connect', (_) {
      debugPrint('[calling] socket CONNECTED to $serverUrl');
      connected.value = true;
      lastError = null;
      _stopRetrying();
      _stuckTimer?.cancel();
      _stuckTimer = null;

      _socket?.emit('joinCall', {'userId': userId});
      debugPrint('Emitting join event for userId: $userId');
      // A new connection is a new socket for the server: anything that was
      // joined before (a call room) has to be joined again.
      for (final callback in List.of(_connectListeners)) {
        try {
          callback();
        } catch (e) {
          debugPrint('[calling] connect listener failed: $e');
        }
      }
      // Messages that waited for the connection go out only after joining, so
      // the server already knows who is answering.
      _flushPending();
    });

    _socket?.on('disconnect', (reason) {
      debugPrint('[calling] socket DISCONNECTED: $reason');
      connected.value = false;
    });

    // Everything the server sends, so a call that rings or closes wrongly can
    // be read straight from the console.
    _socket?.onAny((event, data) {
      if (event == 'iceCandidate' || event == 'ice-candidate') return;
      final text = '$data';
      debugPrint('[calling] <- server "$event": '
          '${text.length > 300 ? '${text.substring(0, 300)}...' : text}');
    });

    for (final event in const ['connect_error', 'connect_timeout']) {
      _socket?.on(event, (err) {
        lastError = '$event: $err';
        connected.value = false;
        debugPrint('[calling] socket FAILED to connect to $serverUrl -> $err');
        if (_isRejection(err)) _retryAfterRejection(generation);
      });
    }

    // One clear verdict a few seconds after start, instead of silence.
    Future.delayed(const Duration(seconds: 8), () {
      if (_socket == null) return;
      debugPrint(isConnected
          ? '[calling] socket check: OK'
          : '[calling] socket check: NOT connected to $serverUrl '
              '(${lastError ?? 'no error yet, still trying'}). '
              'Incoming calls will not arrive over the socket.');
    });

    _socket?.on('error', (data) {
      debugPrint('Socket error: $data');
    });
    _persistent.forEach((event, callback) => _socket?.on(event, callback));
  }

  /// Like [onMessage], but the listener is kept when a screen later calls
  /// [offMessage] for the same event, and on a new socket. One per [event]:
  /// registering again replaces the previous one.
  void onPersistentMessage(String event, Function(dynamic) callback) {
    final old = _persistent[event];
    if (old != null) _socket?.off(event, old);
    _persistent[event] = callback;
    _socket?.on(event, callback);
  }

  /// Live connection state: true while connected. Listen to show a banner or
  /// to know why calls do not arrive.
  final ValueNotifier<bool> connected = ValueNotifier<bool>(false);

  /// Last connection error, or null once connected.
  String? lastError;

  /// Whether the socket is connected right now.
  bool get isConnected => _socket?.connected ?? false;

  /// Connects, joins as [userId], emits [event] once and closes again.
  ///
  /// For when the app has no live socket, for example declining a call from
  /// the notification while the app is terminated. Never throws; gives up
  /// after [timeout].
  static Future<void> sendOnce({
    required String serverUrl,
    required String userId,
    required String event,
    required dynamic data,
    String? token,
    Duration timeout = const Duration(seconds: 8),
  }) async {
    final done = Completer<void>();
    final socket = IO.io(serverUrl, <String, dynamic>{
      'transports': ['websocket'],
      'autoConnect': false,
      // Never share the app's own connection: it carries another token.
      'forceNew': true,
      if (token != null) 'auth': <String, dynamic>{'token': token},
    });
    socket.onConnect((_) {
      socket.emit('joinCall', {'userId': userId});
      socket.emit(event, data);
      // Let the message leave before the socket is closed.
      Future.delayed(const Duration(milliseconds: 600), () {
        if (!done.isCompleted) done.complete();
      });
    });
    socket.onConnectError((_) {
      if (!done.isCompleted) done.complete();
    });
    socket.connect();
    try {
      await done.future.timeout(timeout);
    } catch (_) {}
    socket.dispose();
  }

  /// Events that must not be lost: they decide what the other person sees
  /// (answered, declined, ended) or set the call up.
  static const _important = {
    'accept-call',
    'reject-call',
    'end-call',
    'start-call',
    'make-offer',
    'make-answer',
    'answerAck',
    'joinCallRoom',
  };

  /// Events that tell the other phone how the call ended up; these are also
  /// sent over a short-lived connection when the socket does not come back.
  /// Not `accept-call`: the call has to go on over the connection that
  /// answers, and a short-lived one closes at once. It waits for the socket.
  static const _outcome = {'reject-call', 'end-call'};

  /// A queued message older than this is about a call that is long over.
  static const _pendingLife = Duration(seconds: 40);

  final List<({String event, dynamic data, DateTime at})> _pending = [];
  Timer? _fallbackTimer;

  /// Emits a message/event to the server. While the socket is down, important
  /// events wait for the connection (sent right after joining) instead of
  /// being lost; if it does not return within a few seconds, declined / ended
  /// are sent over a temporary connection.
  void emitMessage(String event, dynamic data) {
    if (isConnected) {
      debugPrint('[calling] -> app emits "$event": ${_loggable(event, data)}');
      _socket?.emit(event, data);
      return;
    }
    if (!_important.contains(event)) {
      debugPrint('[calling] -> app emits "$event" (socket down, dropped)');
      return;
    }
    debugPrint('[calling] socket down, "$event" waits for the connection');
    _pending.add((event: event, data: data, at: DateTime.now()));
    _fallbackTimer ??= Timer(const Duration(seconds: 3), _sendPendingOnce);
    _watchStuck();
  }

  /// A phone's push token lets others ring it: it is never written to a log.
  static Object? _loggable(String event, dynamic data) =>
      event.endsWith('-push-token') || event.endsWith('-voip-token')
          ? '(token hidden)'
          : data;

  void _flushPending() {
    _fallbackTimer?.cancel();
    _fallbackTimer = null;
    final now = DateTime.now();
    final waiting = List.of(_pending);
    _pending.clear();
    for (final item in waiting) {
      if (now.difference(item.at) > _pendingLife) continue;
      debugPrint('[calling] -> app emits "${item.event}" (after reconnect): '
          '${item.data}');
      _socket?.emit(item.event, item.data);
    }
  }

  /// The socket did not come back in time: send the outcome messages through
  /// a one-off connection so the caller still hears the answer.
  Future<void> _sendPendingOnce() async {
    _fallbackTimer = null;
    final toSend =
        _pending.where((item) => _outcome.contains(item.event)).toList();
    if (toSend.isEmpty) return;
    final session = await CallSessionStore.load();
    if (session == null) return;
    _pending.removeWhere((item) => _outcome.contains(item.event));
    final token = await tokenForOneOff();
    for (final item in toSend) {
      debugPrint('[calling] socket still down, sending "${item.event}" over '
          'a temporary connection');
      await SocketService.sendOnce(
        serverUrl: session.serverUrl,
        userId: session.userId,
        event: item.event,
        data: item.data,
        token: token,
      );
    }
  }

  /// Listens for a specific [event] from the server.
  /// The [callback] will be called whenever the event is received.
  void onMessage(String event, Function(dynamic) callback) {
    debugPrint('Listening for socket event: $event');
    _socket?.on(event, callback);
  }

  /// closes the socket connection for a specific [event].
  /// The [callback] will be called whenever the event is received.
  void offMessage(String event, [Function(dynamic)? callback]) {
    debugPrint('close socket for event: $event');
    _socket?.off(event, callback);
    // `off(event)` drops every listener of the event, including persistent ones.
    if (callback == null) {
      final keep = _persistent[event];
      if (keep != null) _socket?.on(event, keep);
    }
  }

  /// Disconnects the socket and releases resources.
  void disconnect() {
    _closeSocket();
    // Signed out: what was still waiting must not go out as the next user.
    _pending.clear();
    _fallbackTimer?.cancel();
    _fallbackTimer = null;
  }

  void _closeSocket() {
    _generation++;
    _stopRetrying();
    _stuckTimer?.cancel();
    _stuckTimer = null;
    connected.value = false;
    final old = _socket;
    _socket = null;
    _session = null;
    if (old == null) return;
    old.clearListeners();
    old.disconnect();
    old.dispose();
  }
}
