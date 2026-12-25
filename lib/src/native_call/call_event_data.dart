// Reads fields out of call data sent by the server or the native side.

import '../../callora.dart';

/// The caller's photo URL from a call payload (socket, push or native
/// extras), or null. Accepts the names a backend is likely to use.
String? callerImageFromData(dynamic data) {
  if (data is! Map) return null;
  for (final key in const [
    'callerImage',
    'callerAvatar',
    'callerPhoto',
    'avatar',
    'image',
  ]) {
    final value = data[key];
    if (value is String && value.isNotEmpty) {
      // A path like "uploads/x.png" becomes a full URL (the app knows its host).
      return CallPhotoCheck.urlResolver?.call(value) ?? value;
    }
  }
  return null;
}

/// Reads the call id out of a socket event payload (a map or the bare id).
dynamic callIdFromEvent(dynamic data) {
  if (data is Map) return data['callId'] ?? data['id'];
  if (data is String && data.isNotEmpty) return data;
  return null;
}

/// Whether an end event belongs to [callId]. An event with no id, or a screen
/// with no id yet, counts as ours. A new call replaces the old one, so the old
/// call's end can arrive later and must not close the new call.
bool isEventForCall(dynamic data, String callId) {
  final id = callIdFromEvent(data);
  return id == null || '$id'.isEmpty || callId.isEmpty || '$id' == callId;
}
