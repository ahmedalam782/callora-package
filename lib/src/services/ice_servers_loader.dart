import 'dart:convert';
import 'dart:io';

/// Fetches short-lived STUN/TURN credentials from the app's API and keeps them
/// in memory until shortly before they expire. Never saved to disk.
class IceServersLoader {
  IceServersLoader({required this.url, this.headers});

  /// Full URL of the endpoint (for example `https://host/api/webrtc/ice-servers`).
  final String url;

  /// Headers for the request, usually the `Authorization` token.
  final Future<Map<String, String>> Function()? headers;

  static const _renewBefore = Duration(minutes: 15);

  List<Map<String, dynamic>>? _servers;
  DateTime? _expiresAt;
  Future<List<Map<String, dynamic>>>? _loading;
  int _generation = 0;

  /// The list in memory, or one request shared by everyone who asks while it is
  /// on its way.
  Future<List<Map<String, dynamic>>> get() {
    final servers = _servers;
    final expiresAt = _expiresAt;
    if (servers != null &&
        expiresAt != null &&
        expiresAt.isAfter(DateTime.now().toUtc().add(_renewBefore))) {
      return Future.value(servers);
    }
    return _loading ??= _fetch(_generation);
  }

  Future<List<Map<String, dynamic>>> _fetch(int generation) async {
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 8);
    try {
      final request = await client.getUrl(Uri.parse(url));
      request.headers.set(HttpHeaders.acceptHeader, 'application/json');
      final extra = await headers?.call();
      extra?.forEach(request.headers.set);
      final response =
          await request.close().timeout(const Duration(seconds: 10));
      final body = await response.transform(utf8.decoder).join();
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw HttpException(
            'ICE servers request failed: ${response.statusCode}',
            uri: Uri.parse(url));
      }
      final data = jsonDecode(body) as Map<String, dynamic>;
      final fetched = (data['iceServers'] as List)
          .map((e) => Map<String, dynamic>.from(e as Map))
          .toList();
      final expiresAt = DateTime.tryParse('${data['expiresAt'] ?? ''}');
      final expiresIn = int.tryParse('${data['expiresIn'] ?? ''}');
      // Cleared while on its way (logout): not for the next user.
      if (generation != _generation) return fetched;
      _servers = fetched;
      _expiresAt = expiresAt != null
          ? expiresAt.toUtc()
          : DateTime.now().toUtc().add(Duration(
              seconds: expiresIn != null && expiresIn > 0 ? expiresIn : 3600));
      return fetched;
    } finally {
      if (generation == _generation) _loading = null;
      client.close(force: true);
    }
  }

  /// Call on logout so the next user doesn't reuse these credentials.
  void clear() {
    _generation++;
    _loading = null;
    _servers = null;
    _expiresAt = null;
  }
}
