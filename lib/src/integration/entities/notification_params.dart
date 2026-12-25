/// Object config for Notification Android.
class NotificationParams {
  const NotificationParams({
    this.id,
    this.showNotification,
    this.subtitle,
    this.callbackText,
    this.isShowCallback,
    this.count,
  });

  final int? id;
  final bool? showNotification;
  final String? subtitle;
  final String? callbackText;
  final bool? isShowCallback;
  final int? count;

  /// إنشاء كائن NotificationParams من JSON
  factory NotificationParams.fromJson(Map<String, dynamic> json) {
    return NotificationParams(
      id: json['id'] as int?,
      showNotification: json['showNotification'] as bool?,
      subtitle: json['subtitle'] as String?,
      callbackText: json['callbackText'] as String?,
      isShowCallback: json['isShowCallback'] as bool?,
      count: json['count'] as int?,
    );
  }

  /// تحويل كائن NotificationParams إلى JSON
  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'showNotification': showNotification,
      'subtitle': subtitle,
      'callbackText': callbackText,
      'isShowCallback': isShowCallback,
      'count': count,
    };
  }
}
