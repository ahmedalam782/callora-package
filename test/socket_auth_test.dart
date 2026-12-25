// The call token on the socket, against a small stand-in for the server that
// speaks just enough of the Socket.IO protocol.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:callora/callora.dart';
import 'package:callora/src/call_session_store.dart';
import 'package:callora/src/native_call/call_events.dart';
import 'package:callora/src/native_call/calling_kit_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeServer {
  FakeServer._(this._http);
  final HttpServer _http;

  /// Which tokens are accepted.
  bool Function(String? token) accepts = (_) => true;

  /// How many connection attempts get no answer at all, as on a half-open one.
  int silent = 0;

  /// The token of each connection attempt, in order (null: none sent).
  final attempts = <String?>[];

  /// Events received on accepted connections: (token, event, data).
  final events = <(String?, String, dynamic)>[];
  final _sockets = <WebSocket>[];

  String get url => 'http://127.0.0.1:${_http.port}';

  static Future<FakeServer> start() async {
    final server =
        FakeServer._(await HttpServer.bind(InternetAddress.loopbackIPv4, 0));
    server._http.listen((request) async {
      final socket = await WebSocketTransformer.upgrade(request);
      server._serve(socket);
    });
    return server;
  }

  void _serve(WebSocket socket) {
    _sockets.add(socket);
    String? token;
    socket.add('0{"sid":"engine","upgrades":[],"pingInterval":25000,'
        '"pingTimeout":20000,"maxPayload":1000000}');
    socket.listen((dynamic raw) {
      final message = '$raw';
      if (message.startsWith('40')) {
        final body = message.substring(2);
        token = body.isEmpty ? null : (jsonDecode(body) as Map)['token'];
        attempts.add(token);
        if (silent > 0) {
          silent--;
          return;
        }
        socket.add(accepts(token)
            ? '40{"sid":"socket${attempts.length}"}'
            : '44{"message":"unauthorized"}');
      } else if (message.startsWith('42')) {
        final packet = jsonDecode(message.substring(2)) as List;
        events.add((token, packet[0] as String, packet[1]));
      }
    }, onError: (_) {});
  }

  Future<void> dropConnections() async {
    for (final socket in List.of(_sockets)) {
      await socket.close();
    }
    _sockets.clear();
  }

  Future<void> close() async {
    await dropConnections();
    await _http.close(force: true);
  }
}

Future<void> until(bool Function() done, [String what = 'condition']) async {
  for (var i = 0; i < 500; i++) {
    if (done()) return;
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
  fail('timed out waiting for $what');
}

void main() {
  late FakeServer server;
  late SocketService service;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    server = await FakeServer.start();
    service = SocketService()
      ..rejectionRetryDelays = const [Duration(milliseconds: 100)];
  });

  tearDown(() async {
    service.disconnect();
    Callora.socketService.disconnect();
    Callora.socketService.tokenProvider = null;
    await server.close();
  });

  Future<void> connect([String user = 'sara']) =>
      service.init(serverUrl: server.url, userId: user);

  test('the token goes in the handshake, before joinCall', () async {
    service.tokenProvider = () async => 'token-1';
    await connect();
    await until(() => server.events.isNotEmpty, 'joinCall');
    expect(server.attempts.first, 'token-1');
    expect(server.events.first.$2, 'joinCall');
    expect(await CallSessionStore.loadToken(), 'token-1');
  });

  test('without a provider no token is sent', () async {
    await connect();
    await until(() => service.isConnected, 'connection');
    expect(server.attempts, [null]);
  });

  test('a refused socket tries again with a fresh token and recovers',
      () async {
    var asked = 0;
    service.tokenProvider = () async => asked++ == 0 ? 'expired' : 'good';
    server.accepts = (token) => token == 'good';
    await connect();
    await until(() => service.isConnected, 'recovery');
    expect(server.attempts, ['expired', 'good']);
    expect(service.lastError, isNull);
    await until(() => server.events.any((e) => e.$2 == 'joinCall'), 'joinCall');
    expect(server.events.every((e) => e.$1 == 'good'), isTrue);
  });

  test('a refused socket keeps trying, and says why', () async {
    service.tokenProvider = () async => 'bad';
    server.accepts = (_) => false;
    await connect();
    await until(() => server.attempts.length >= 3, 'three attempts');
    expect(service.isConnected, isFalse);
    expect(service.lastError, contains('unauthorized'));
  });

  test('closing the socket stops the retries', () async {
    service.tokenProvider = () async => 'bad';
    server.accepts = (_) => false;
    await connect();
    await until(() => server.attempts.isNotEmpty, 'first attempt');
    service.disconnect();
    final seen = server.attempts.length;
    await Future<void>.delayed(const Duration(milliseconds: 400));
    expect(server.attempts.length, seen);
  });

  test('a failing provider still completes the handshake', () async {
    service.tokenProvider = () async => throw StateError('no network');
    await connect();
    await until(() => server.attempts.isNotEmpty, 'handshake');
    expect(server.attempts.first, isNull);
  });

  test('a reconnection asks for the token again', () async {
    var asked = 0;
    service.tokenProvider = () async => 'token-${++asked}';
    await connect();
    await until(() => service.isConnected, 'connection');
    await server.dropConnections();
    await until(() => server.attempts.length >= 2 && service.isConnected,
        'reconnection');
    expect(server.attempts.last, isNot(server.attempts.first));
  });

  // The socket library hands back the cached connection of an address without
  // a path, with the first caller's options: the old user's token.
  test('signing in as another user opens a new connection with its token',
      () async {
    service.tokenProvider = () async => 'sara-token';
    await connect('sara');
    await until(() => service.isConnected, 'first user');
    service.disconnect();
    service.tokenProvider = () async => 'omar-token';
    await connect('omar');
    await until(
        () => server.events.any((e) => e.$1 == 'omar-token'), 'second user');
    expect(server.attempts, ['sara-token', 'omar-token']);
    expect(service.isConnected, isTrue);
  });

  test('two services to one address do not share a connection', () async {
    final other = SocketService()..tokenProvider = () async => 'two';
    addTearDown(other.disconnect);
    service.tokenProvider = () async => 'one';
    await connect();
    await until(() => service.isConnected, 'first');
    await other.init(serverUrl: server.url, userId: 'omar');
    await until(() => server.attempts.length == 2, 'second connection');
    expect(server.attempts, ['one', 'two']);
  });

  test('a one-off connection sends its own token', () async {
    await SocketService.sendOnce(
      serverUrl: server.url,
      userId: 'sara',
      token: 'one-off',
      event: 'reject-call',
      data: {'callId': 'c1'},
    );
    await until(() => server.events.length >= 2, 'both events');
    expect(server.attempts, ['one-off']);
    expect(server.events.map((e) => e.$2), ['joinCall', 'reject-call']);
  });

  group('declining while the app is closed', () {
    setUp(() async {
      await CallSessionStore.save(serverUrl: server.url, userId: 'sara');
      await CallSessionStore.saveToken('saved-token');
    });

    Future<void> decline(String? callToken) async {
      await declineCallWithSocket(
          callId: 'c1',
          callerId: 'ahmed',
          receiverId: 'sara',
          callToken: callToken);
      await until(
          () => server.events.any((e) => e.$2 == 'reject-call'), 'decline');
    }

    test('uses the token that came with the push', () async {
      await decline('push-token');
      expect(server.attempts, ['push-token']);
    });

    test('falls back to the saved token', () async {
      await decline(null);
      expect(server.attempts, ['saved-token']);
    });
  });

  test('a decline also goes over a new connection, the socket may be dead',
      () async {
    await Callora.socketService.init(serverUrl: server.url, userId: 'sara');
    await until(() => Callora.socketService.isConnected, 'connection');
    await CallSessionStore.save(serverUrl: server.url, userId: 'sara');

    await declineCallWithSocket(
        callId: 'c1',
        callerId: 'ahmed',
        receiverId: 'sara',
        callToken: 'push-token');

    Iterable<String?> declines() =>
        server.events.where((e) => e.$2 == 'reject-call').map((e) => e.$1);
    await until(() => declines().length == 2, 'both declines');
    expect(declines(), unorderedEquals([null, 'push-token']));
  });

  group('the saved token', () {
    test('is removed at logout and when another user signs in', () async {
      await CallSessionStore.save(serverUrl: 'a', userId: 'sara');
      await CallSessionStore.saveToken('hers');
      await CallSessionStore.save(serverUrl: 'a', userId: 'sara');
      expect(await CallSessionStore.loadToken(), 'hers');
      await CallSessionStore.save(serverUrl: 'a', userId: 'omar');
      expect(await CallSessionStore.loadToken(), isNull);

      await CallSessionStore.saveToken('his');
      await CallSessionStore.clear();
      expect(await CallSessionStore.loadToken(), isNull);
    });
  });

  // Signing out while a token is on its way must not leave it on the phone.
  test('a token that arrives after logout is not saved or used', () async {
    await CallSessionStore.save(serverUrl: 'a', userId: 'sara');
    final slow = Completer<String?>();
    service.tokenProvider = () => slow.future;
    final asked = service.currentToken();
    service.tokenProvider = null; // logout
    await CallSessionStore.clear();
    slow.complete('hers');
    expect(await asked, isNull);
    expect(await CallSessionStore.loadToken(), isNull);
  });

  // An app may call initialize again (launch, then its home page) with a new
  // closure while the first token is still on its way.
  test('a new provider during a fetch does not lose the connection attempt',
      () async {
    final slow = Completer<String?>();
    service.tokenProvider = () => slow.future;
    await connect();
    await Future<void>.delayed(const Duration(milliseconds: 200));
    service.tokenProvider = () async => 'newer';
    slow.complete('first');
    await until(() => server.attempts.isNotEmpty, 'handshake');
    expect(server.attempts.first, 'first');
  });

  test('the call token of a push reaches the native ring record', () async {
    final call = CallPayload.fromMap({
      'callId': 'c1',
      'callerId': 'ahmed',
      'receiverId': 'sara',
      'callerName': 'Ahmed',
      'callType': 'voice',
      'callToken': 'push-token',
    })!;
    final params = await CallingKitService.buildCallKitParams(call.toMap());
    expect(params.extra?['callToken'], 'push-token');
  });

  test('a connection that gets no answer is started over', () async {
    service.stuckAfter = const Duration(milliseconds: 200);
    server.silent = 1;
    await connect();
    service.emitMessage('accept-call', {'callId': 'c1'});
    await until(
        () => server.events.any((e) => e.$2 == 'accept-call'), 'accept-call');
    expect(server.attempts, [null, null]);
  });

  test('a phone that cannot get a token in time uses the saved one', () async {
    await CallSessionStore.save(serverUrl: server.url, userId: 'sara');
    await CallSessionStore.saveToken('saved');
    service.tokenProvider = () async => throw TimeoutException('waking up');
    await connect();
    await until(() => service.isConnected, 'connection');
    expect(server.attempts, ['saved']);
  });

  test('a decline made while the socket is down goes out when it returns',
      () async {
    await CallSessionStore.save(serverUrl: server.url, userId: 'sara');
    await Callora.socketService.init(serverUrl: server.url, userId: 'sara');
    final declined = declineCallWithSocket(
        callId: 'c1', receiverId: 'sara', callerId: 'ahmed');
    // Once over the app's socket, once over the short-lived one.
    await until(
        () => server.events.where((e) => e.$2 == 'reject-call').length == 2,
        'reject-call twice');
    await declined;
  });
}
