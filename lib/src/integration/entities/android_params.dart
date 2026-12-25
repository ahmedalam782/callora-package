/// Object config for Android.
class AndroidParams {
  const AndroidParams({
    this.isCustomNotification,
    this.isCustomSmallExNotification,
    this.isShowLogo,
    this.isShowCallID,
    this.ringtonePath,
    this.backgroundColor,
    this.backgroundUrl,
    this.actionColor,
    this.textColor,
    this.incomingCallNotificationChannelName,
    this.missedCallNotificationChannelName,
    this.isShowFullLockedScreen,
    this.isImportant,
    this.isBot,
  });

  /// Using custom notifications.
  final bool? isCustomNotification;

  /// Using custom notification small on some devices clipped out in android.
  final bool? isCustomSmallExNotification;

  /// Show logo app inside full screen.
  final bool? isShowLogo;

  /// Show call id app inside full screen.
  final bool? isShowCallID;

  /// Name of a file in `res/raw`, without its extension (for example
  /// `callora_ringtone`). Callora ships `callora_ringtone`; an app replaces it
  /// by adding a file of the same name to its own `res/raw`.
  final String? ringtonePath;

  /// Incoming call screen background color.
  final String? backgroundColor;

  /// Using image background for Incoming call screen. example: http://... https://... or "assets/abc.png"
  final String? backgroundUrl;

  /// Color used in button/text on notification.
  final String? actionColor;

  /// Color used for the text in the full screen notification
  final String? textColor;

  /// Notification channel name of incoming call.
  final String? incomingCallNotificationChannelName;

  /// Notification channel name of missed call.
  final String? missedCallNotificationChannelName;

  /// Show full locked screen.
  final bool? isShowFullLockedScreen;

  /// Caller is important to the user of this device with regards to how frequently they interact.
  /// https://developer.android.com/reference/androidx/core/app/Person#isImportant()
  final bool? isImportant;

  /// Used primarily to identify automated tooling.
  /// https://developer.android.com/reference/androidx/core/app/Person#isBot()
  final bool? isBot;

  /// إنشاء كائن AndroidParams من JSON
  factory AndroidParams.fromJson(Map<String, dynamic> json) {
    return AndroidParams(
      isCustomNotification: json['isCustomNotification'] as bool?,
      isCustomSmallExNotification: json['isCustomSmallExNotification'] as bool?,
      isShowLogo: json['isShowLogo'] as bool?,
      isShowCallID: json['isShowCallID'] as bool?,
      ringtonePath: json['ringtonePath'] as String?,
      backgroundColor: json['backgroundColor'] as String?,
      backgroundUrl: json['backgroundUrl'] as String?,
      actionColor: json['actionColor'] as String?,
      textColor: json['textColor'] as String?,
      incomingCallNotificationChannelName:
          json['incomingCallNotificationChannelName'] as String?,
      missedCallNotificationChannelName:
          json['missedCallNotificationChannelName'] as String?,
      isShowFullLockedScreen: json['isShowFullLockedScreen'] as bool?,
      isImportant: json['isImportant'] as bool?,
      isBot: json['isBot'] as bool?,
    );
  }

  /// تحويل كائن AndroidParams إلى JSON
  Map<String, dynamic> toJson() {
    return {
      'isCustomNotification': isCustomNotification,
      'isCustomSmallExNotification': isCustomSmallExNotification,
      'isShowLogo': isShowLogo,
      'isShowCallID': isShowCallID,
      'ringtonePath': ringtonePath,
      'backgroundColor': backgroundColor,
      'backgroundUrl': backgroundUrl,
      'actionColor': actionColor,
      'textColor': textColor,
      'incomingCallNotificationChannelName':
          incomingCallNotificationChannelName,
      'missedCallNotificationChannelName': missedCallNotificationChannelName,
      'isShowFullLockedScreen': isShowFullLockedScreen,
      'isImportant': isImportant,
      'isBot': isBot,
    };
  }
}
