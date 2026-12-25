import '../models/call_labels.dart';

/// Words for the messages the package shows by itself, in the app's language.
class CallMessages {
  const CallMessages._();

  static bool _arabic(String? code) =>
      (code ?? '').toLowerCase().startsWith('ar');

  static String noInternet(String? code) => _arabic(code)
      ? 'لا يوجد اتصال بالإنترنت. تحقق من الشبكة وحاول مرة أخرى.'
      : 'No internet connection. Check your network and try again.';

  static String connectionFailed(String? code) => _arabic(code)
      ? 'تعذّر الاتصال بخادم المكالمات. حاول مرة أخرى بعد قليل.'
      : 'Could not reach the call server. Try again in a moment.';

  static String permissionDenied(String? code) => _arabic(code)
      ? 'اسمح باستخدام الميكروفون (والكاميرا لمكالمات الفيديو) من الإعدادات لإجراء المكالمات.'
      : 'Allow the microphone (and the camera for video calls) in Settings to make calls.';

  static String callFailed(String? code) =>
      _arabic(code) ? 'حدث خطأ في المكالمة' : 'Call error';

  static String iceFailed(String? code) => _arabic(code)
      ? 'تعذّر تجهيز المكالمة. قد لا تعمل بين شبكتين مختلفتين.'
      : 'Call setup failed. Calls across different networks may not work.';

  /// Language of the labels in use, falling back to the labels' own text.
  static String? codeFromLabels() =>
      CallLabels.current.incomingCall.contains(RegExp(r'[؀-ۿ]')) ? 'ar' : 'en';
}
