/// The data of a call, as the server sends it in `incomingCall` and in a push.
class CallPayload {
  const CallPayload({
    required this.callId,
    this.callerId,
    this.receiverId,
    this.callerName,
    this.callType,
    this.callerImage,
    this.callToken,
  });

  final dynamic callId;
  final dynamic callerId;
  final dynamic receiverId;
  final dynamic callerName;
  final dynamic callType;
  final String? callerImage;

  /// A push's short-lived token that can only decline this call.
  final String? callToken;

  /// `null` when [data] is not a call (no `callId`).
  static CallPayload? fromMap(Map<String, dynamic> data) {
    final callId = data['callId'];
    if (callId == null || '$callId'.isEmpty) return null;
    return CallPayload(
      callId: callId,
      callerId: data['callerId'],
      receiverId: data['receiverId'],
      callerName: data['callerName'],
      callType: data['callType'],
      callToken: _firstNonEmpty(data, const ['callToken']),
      callerImage: _firstNonEmpty(data, const [
        'callerImage',
        'callerAvatar',
        'callerPhoto',
        'avatar',
        'image',
      ]),
    );
  }

  /// The map the ring notification expects.
  Map<String, dynamic> toMap() => {
        'callId': callId,
        'callerId': callerId,
        'receiverId': receiverId,
        'callerName': callerName,
        'callType': callType,
        if (callerImage != null) 'callerImage': callerImage,
        if (callToken != null) 'callToken': callToken,
      };

  /// Values of `callStatus` / `status` / `type` / `event` that mean the call is
  /// over before it was answered. Compared lower-case, without `_`, `-`, space.
  static const _endedStatuses = {
    'callcancelled',
    'callcanceled',
    'cancelled',
    'canceled',
    'callended',
    'ended',
    'callmissed',
    'missed',
    'calltimeout',
    'timeout',
    'callrejected',
    'rejected',
  };

  /// Whether a push [data] reports an ended call instead of a new one.
  static bool isEndedPush(Map<String, dynamic> data) {
    for (final key in const ['callStatus', 'status', 'type', 'event']) {
      final value =
          data[key]?.toString().toLowerCase().replaceAll(RegExp(r'[_\- ]'), '');
      if (value != null && _endedStatuses.contains(value)) return true;
    }
    return false;
  }

  static String? _firstNonEmpty(Map<String, dynamic> data, List<String> keys) {
    for (final key in keys) {
      final value = data[key];
      if (value is String && value.isNotEmpty) return value;
    }
    return null;
  }
}
