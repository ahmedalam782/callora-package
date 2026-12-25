/// What can stop a call from starting.
enum CallPreflightResult {
  ok,
  missingId,
  permissionDenied,
  noInternet,
  noSocket,
}

/// Checks everything a call needs before it starts: ids, microphone / camera,
/// internet and the call socket. Each check is given in (dependency injection),
/// so the order and the result are testable without a phone.
class CallPreflight {
  const CallPreflight({
    required this.ensurePermissions,
    required this.hasInternet,
    required this.waitForSocket,
  });

  final Future<bool> Function({required bool video}) ensurePermissions;
  final Future<bool> Function() hasInternet;
  final Future<bool> Function() waitForSocket;

  Future<CallPreflightResult> check({
    required String receiverId,
    required String callerId,
    required bool video,
  }) async {
    // An empty id would be sent to the server and ring nobody.
    if (receiverId.trim().isEmpty || callerId.trim().isEmpty) {
      return CallPreflightResult.missingId;
    }
    if (!await ensurePermissions(video: video)) {
      return CallPreflightResult.permissionDenied;
    }
    if (!await hasInternet()) return CallPreflightResult.noInternet;
    if (!await waitForSocket()) return CallPreflightResult.noSocket;
    return CallPreflightResult.ok;
  }
}
