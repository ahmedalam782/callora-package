import 'dart:async';
import 'dart:convert';

import 'package:callora/callora.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'push.dart';

final navigatorKey = GlobalKey<NavigatorState>();

const _sessionKey = 'example.session';
const _serverKey = 'example.server';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await _useLocalSounds();
  await initPush();
  final prefs = await SharedPreferences.getInstance();
  final saved = prefs.getString(_sessionKey);
  final session = saved == null
      ? null
      : Session.fromJson(jsonDecode(saved) as Map<String, dynamic>);
  runApp(ExampleApp(session: session, server: prefs.getString(_serverKey)));
}

/// Everything the calling package needs from an app.
void startCalling(Session session) {
  Callora.initialize(
    socketServerUrl: '${session.server}/',
    currentUserId: session.uuid,
    navigatorKey: navigatorKey,
    appName: 'Callora Example',
    iceServersUrl: '${session.server}/api/webrtc/ice-servers',
    // Signs the call socket and the ICE request. A real app returns the token
    // its own server got from the call server, renewing it when needed.
    tokenProvider: () async => session.token,
    // Lets the server ring this phone while the app is closed.
    pushTokenProvider: pushAvailable ? pushToken : null,
  );
  unawaited(preparePush(session.uuid));
}

class ExampleApp extends StatefulWidget {
  const ExampleApp({super.key, this.session, this.server});

  final Session? session;
  final String? server;

  @override
  State<ExampleApp> createState() => _ExampleAppState();
}

class _ExampleAppState extends State<ExampleApp> {
  late Session? _session = widget.session;
  late String? _server = widget.server;

  @override
  void initState() {
    super.initState();
    final session = _session;
    if (session != null) {
      // The navigator must exist before a pending call can open its screen.
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => startCalling(session),
      );
    }
  }

  Future<void> _signedIn(Session session) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_sessionKey, jsonEncode(session.toJson()));
    await prefs.setString(_serverKey, session.server);
    startCalling(session);
    setState(() {
      _session = session;
      _server = session.server;
    });
  }

  Future<void> _signOut() async {
    final session = _session;
    if (session == null) return;
    await Callora.logout();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_sessionKey);
    setState(() => _session = null);
  }

  @override
  Widget build(BuildContext context) {
    final session = _session;
    return MaterialApp(
      navigatorKey: navigatorKey,
      title: 'Callora Example',
      home: session == null
          ? LoginPage(server: _server, onSignedIn: _signedIn)
          : HomePage(session: session, onSignOut: _signOut),
    );
  }
}

class LoginPage extends StatefulWidget {
  const LoginPage({super.key, this.server, required this.onSignedIn});

  final String? server;
  final Future<void> Function(Session session) onSignedIn;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  // Typed at run time: a quick tunnel gets a new address on every run.
  late final _server = TextEditingController(
    text: widget.server ?? 'http://10.0.2.2:3000',
  );
  final _username = TextEditingController();
  final _password = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _server.dispose();
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final session = await login(
        _server.text,
        _username.text.trim(),
        _password.text,
      );
      await widget.onSignedIn(session);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Callora test login')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          TextField(
            controller: _server,
            keyboardType: TextInputType.url,
            autocorrect: false,
            decoration: const InputDecoration(labelText: 'Server URL'),
          ),
          TextField(
            controller: _username,
            autocorrect: false,
            decoration: const InputDecoration(
              labelText: 'User (ahmed, sara or omar)',
            ),
          ),
          TextField(
            controller: _password,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'Test password'),
          ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: Text(_busy ? 'Signing in...' : 'Sign in'),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 16),
              child: Text(_error!),
            ),
        ],
      ),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key, required this.session, required this.onSignOut});

  final Session session;
  final Future<void> Function() onSignOut;

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late Future<List<Contact>> _contacts = _loadContacts();

  /// An expired or rejected token means signing in again. Without that, calls
  /// would quietly run without TURN.
  Future<List<Contact>> _loadContacts() async {
    try {
      return await fetchContacts(widget.session);
    } on ApiException catch (e) {
      if (e.status == 401) await widget.onSignOut();
      rethrow;
    }
  }

  Future<void> _call(Contact contact, CallType type) => Callora.startCall(
    callerId: widget.session.uuid,
    receiverId: contact.uuid,
    receiverName: contact.name,
    receiverImage: contact.image,
    callType: type,
  );

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.session.name),
        actions: [
          TextButton(
            onPressed: widget.onSignOut,
            child: const Text('Sign out'),
          ),
        ],
      ),
      body: Column(
        children: [
          ValueListenableBuilder<bool>(
            valueListenable: Callora.socketService.connected,
            builder: (_, connected, _) => ListTile(
              title: Text(
                connected
                    ? 'Call server: connected'
                    : 'Call server: not connected',
              ),
              subtitle: Text(
                '${widget.session.server}\n${pushAvailable ? 'Push: on' : 'Push: off (no Firebase config)'}',
              ),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<Contact>>(
              future: _contacts,
              builder: (_, snapshot) {
                if (snapshot.hasError) {
                  return Center(
                    child: TextButton(
                      onPressed: () =>
                          setState(() => _contacts = _loadContacts()),
                      child: Text('${snapshot.error}\nTap to retry'),
                    ),
                  );
                }
                final contacts = snapshot.data;
                if (contacts == null) {
                  return const Center(child: CircularProgressIndicator());
                }
                return ListView(
                  children: [
                    for (final contact in contacts)
                      ListTile(
                        title: Text(contact.name),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              tooltip: 'Voice call',
                              icon: const Icon(Icons.call),
                              onPressed: () => _call(contact, CallType.audio),
                            ),
                            IconButton(
                              tooltip: 'Video call',
                              icon: const Icon(Icons.videocam),
                              onPressed: () => _call(contact, CallType.video),
                            ),
                          ],
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

/// Plays the sounds in `assets/sounds` (not kept in git) when they are there:
/// `receiver_ring.mp3` for the phone that rings, `caller_tone.mp3` for the
/// caller. Without them the package's own sounds play. Shows how an app uses
/// `CallSounds.configure`.
Future<void> _useLocalSounds() async {
  Future<String?> found(String name) async {
    try {
      await rootBundle.load('assets/sounds/$name');
      return 'assets/sounds/$name';
    } catch (_) {
      return null;
    }
  }

  CallSounds.configure(
    ringtoneAsset: await found('receiver_ring.mp3'),
    ringbackAsset: await found('caller_tone.mp3'),
  );
}
