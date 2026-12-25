import 'dart:convert';
import 'dart:io';

/// A signed-in test user of the callora backend.
class Session {
  const Session({
    required this.server,
    required this.token,
    required this.uuid,
    required this.name,
  });

  /// Without a trailing slash, for example `https://abc.trycloudflare.com`.
  final String server;
  final String token;
  final String uuid;
  final String name;

  Map<String, String> get headers => {'Authorization': 'Bearer $token'};

  Map<String, dynamic> toJson() =>
      {'server': server, 'token': token, 'uuid': uuid, 'name': name};

  static Session fromJson(Map<String, dynamic> json) => Session(
        server: json['server'] as String,
        token: json['token'] as String,
        uuid: json['uuid'] as String,
        name: json['name'] as String,
      );
}

class Contact {
  const Contact({required this.uuid, required this.name, this.image});
  final String uuid;
  final String name;
  final String? image;
}

class ApiException implements Exception {
  const ApiException(this.status, this.message);
  final int status;
  final String message;

  @override
  String toString() => message;
}

String normalizeServer(String input) =>
    input.trim().replaceAll(RegExp(r'/+$'), '');

Future<Map<String, dynamic>> _request(
  String method,
  String url, {
  Map<String, String> headers = const {},
  Object? body,
}) async {
  final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
  try {
    final request = await client.openUrl(method, Uri.parse(url));
    headers.forEach(request.headers.set);
    if (body != null) {
      request.headers.contentType = ContentType.json;
      request.write(jsonEncode(body));
    }
    final response = await request.close().timeout(const Duration(seconds: 10));
    final text = await response.transform(utf8.decoder).join();
    final data = text.startsWith('{')
        ? jsonDecode(text) as Map<String, dynamic>
        : <String, dynamic>{};
    if (response.statusCode != 200) {
      throw ApiException(response.statusCode,
          '${response.statusCode}: ${data['message'] ?? 'request failed'}');
    }
    return data;
  } finally {
    client.close(force: true);
  }
}

Future<Session> login(String server, String username, String password) async {
  final base = normalizeServer(server);
  final data = await _request('POST', '$base/api/auth/login',
      body: {'username': username, 'password': password});
  final user = data['user'] as Map<String, dynamic>;
  return Session(
    server: base,
    token: data['token'] as String,
    uuid: user['uuid'] as String,
    name: user['name'] as String,
  );
}

Future<List<Contact>> fetchContacts(Session session) async {
  final data = await _request('GET', '${session.server}/api/users',
      headers: session.headers);
  return [
    for (final user in data['users'] as List)
      if (user['uuid'] != session.uuid)
        Contact(
          uuid: user['uuid'] as String,
          name: user['name'] as String,
          image: user['image'] as String?,
        ),
  ];
}
