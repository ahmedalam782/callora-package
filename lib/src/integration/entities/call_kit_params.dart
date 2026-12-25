import 'entities.dart';

/// Object config for General.
class CallKitParams {
  const CallKitParams({
    this.id,
    this.nameCaller,
    this.appName,
    this.avatar,
    this.handle,
    this.type,
    this.normalHandle,
    this.duration,
    this.textAccept,
    this.textDecline,
    this.missedCallNotification,
    this.extra,
    this.headers,
    this.android,
    this.ios,
  });

  final String? id;
  final String? nameCaller;
  final String? appName;
  final String? avatar;
  final String? handle;
  final int? type;
  final int? normalHandle;
  final int? duration;
  final String? textAccept;
  final String? textDecline;
  final NotificationParams? missedCallNotification;
  final Map<String, dynamic>? extra;
  final Map<String, dynamic>? headers;
  final AndroidParams? android;
  final IOSParams? ios;

  /// إنشاء كائن CallKitParams من JSON
  factory CallKitParams.fromJson(Map<String, dynamic> json) {
    return CallKitParams(
      id: json['id'] as String?,
      nameCaller: json['nameCaller'] as String?,
      appName: json['appName'] as String?,
      avatar: json['avatar'] as String?,
      handle: json['handle'] as String?,
      type: json['type'] as int?,
      normalHandle: json['normalHandle'] as int?,
      duration: json['duration'] as int?,
      textAccept: json['textAccept'] as String?,
      textDecline: json['textDecline'] as String?,
      missedCallNotification: json['missedCallNotification'] != null
          ? NotificationParams.fromJson(json['missedCallNotification'])
          : null,
      extra: json['extra'] as Map<String, dynamic>?,
      headers: json['headers'] as Map<String, dynamic>?,
      android: json['android'] != null
          ? AndroidParams.fromJson(json['android'])
          : null,
      ios: json['ios'] != null ? IOSParams.fromJson(json['ios']) : null,
    );
  }

  /// تحويل كائن CallKitParams إلى JSON
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'nameCaller': nameCaller,
      'appName': appName,
      'avatar': avatar,
      'handle': handle,
      'type': type,
      'normalHandle': normalHandle,
      'duration': duration,
      'textAccept': textAccept,
      'textDecline': textDecline,
      'missedCallNotification': missedCallNotification?.toJson(),
      'extra': extra,
      'headers': headers,
      'android': android?.toJson(),
      'ios': ios?.toJson(),
    };
  }
}
