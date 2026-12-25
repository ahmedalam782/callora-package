import '../utils/call_log.dart';

/// Gives a new peer connection its ICE (STUN / TURN) servers.
///
/// Uses the [provider]; when there is none, it fails or returns nothing, it
/// falls back to public STUN (calls then work on the same network only).
class IceServersResolver {
  const IceServersResolver({this.provider});

  final Future<List<Map<String, dynamic>>> Function()? provider;

  static const List<Map<String, dynamic>> fallback = [
    {'urls': 'stun:stun.l.google.com:19302'},
  ];

  Future<List<Map<String, dynamic>>> resolve() async {
    final load = provider;
    if (load == null) return _use(fallback, 'no provider set, public STUN');
    try {
      final servers = await load();
      if (servers.isEmpty) {
        return _use(fallback, 'server list empty, public STUN');
      }
      return _use(servers, 'from the app server');
    } catch (e) {
      callLog('failed to load ICE servers, using fallback STUN: $e');
      return _use(fallback, 'load failed, public STUN');
    }
  }

  /// One console line saying whether a TURN relay is available. Without TURN,
  /// phones on different networks usually cannot connect their audio / video.
  List<Map<String, dynamic>> _use(
      List<Map<String, dynamic>> servers, String why) {
    var stun = 0;
    var turn = 0;
    for (final s in servers) {
      final urls = s['urls'];
      for (final u in urls is List ? urls : [urls]) {
        final url = '$u'.toLowerCase();
        if (url.startsWith('turn')) {
          turn++;
        } else if (url.startsWith('stun')) {
          stun++;
        }
      }
    }
    callLog('ICE servers ($why): stun=$stun turn=$turn'
        '${turn == 0 ? '  <-- NO TURN: calls across different networks may fail' : ''}');
    return servers;
  }
}
