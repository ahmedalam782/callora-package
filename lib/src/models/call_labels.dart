import 'call_labels_arabic.dart';

/// The words on the call screens. English by default; the host app can supply
/// its own (see [CallLabels.arabic] and [CallLabels.forLanguage]) through
/// `Callora.initialize`.
class CallLabels {
  const CallLabels({
    this.appName = '',
    this.privateCall = 'Private call',
    this.voiceCall = 'Voice call',
    this.videoCall = 'Video call',
    this.contactRole = '',
    this.incomingCall = 'Incoming call',
    this.incomingPrompt = '',
    this.incomingSafetyHint = '',
    this.calling = 'Calling',
    this.outgoingHint = '',
    this.accept = 'Accept',
    this.decline = 'Decline',
    this.cancel = 'Cancel call',
    this.end = 'End call',
    this.mute = 'Mute',
    this.unmute = 'Unmute',
    this.speaker = 'Speaker',
    this.keypad = 'Keypad',
    this.hideKeypad = 'Hide',
    this.camera = 'Camera',
    this.flipCamera = 'Flip',
    this.callEnded = 'Call ended',
    this.endedTitle = '',
    this.endedSubtitle = '',
    this.callAgain = 'Call again',
    this.close = 'Close',
    this.connecting = 'Connecting…',
    this.connectingVideo = 'Connecting video',
    this.reconnecting = 'Reconnecting…',
    this.cameraOff = 'Camera is off',
    this.connectionError = 'Connection error',
    this.retry = 'Retry',
    this.missedCall = 'Missed call',
    this.unknownCaller = 'Unknown caller',
    this.lockScreenTitle = 'Answer calls from the lock screen',
    this.lockScreenBody =
        'Allow display over other apps, so an incoming call opens full screen like a normal phone call. You can turn it off any time.',
    this.allow = 'Allow',
    this.notNow = 'Not now',
    this.openSettings = 'Open settings',
  });

  /// Shown in the header when `CallBranding.appName` is not set. Empty hides it
  /// unless `CallBranding` provides a name.
  final String appName;

  /// Default subtitle under the app name in the header (`"Private call"` /
  /// `"مكالمة خاصة"`). Overridden when `CallBranding.subtitle` is non-null.
  final String privateCall;

  final String voiceCall;
  final String videoCall;

  /// Role line under the contact's name (e.g. `"Support agent"`).
  /// Empty hides the line.
  final String contactRole;

  final String incomingCall;

  /// Helper line above Accept / Decline on the incoming call screen (e.g.
  /// `"Your order is on its way"`). Empty hides it.
  final String incomingPrompt;

  /// Optional safety note under Accept / Decline (e.g.
  /// `"Answer only when it is safe"`). Empty hides it.
  final String incomingSafetyHint;

  final String calling;

  /// Optional footer line at the bottom of the outgoing call screen (e.g.
  /// `"Connecting you…"`). Empty hides it.
  final String outgoingHint;

  final String accept;
  final String decline;
  final String cancel;
  final String end;
  final String mute;
  final String unmute;
  final String speaker;
  final String keypad;
  final String hideKeypad;
  final String camera;
  final String flipCamera;
  final String callEnded;

  /// Optional heading shown above the buttons after a call ends (e.g.
  /// `"Thanks for calling"`). Empty hides it.
  final String endedTitle;

  /// Optional reassurance line under [endedTitle]. Supports `{name}` which is
  /// replaced with the contact's first name (e.g. `"{name} will write to you"`
  /// -> `"Alex will write to you"`). Empty hides it.
  final String endedSubtitle;

  /// Secondary redial button on the ended call screen.
  final String callAgain;

  final String close;
  final String connectingVideo;

  /// Shown instead of the timer until an answered call connects.
  final String connecting;

  /// Shown instead of the timer while the other side's connection dropped.
  final String reconnecting;

  /// Shown under the contact's picture when their camera is off.
  final String cameraOff;
  final String connectionError;
  final String retry;
  final String missedCall;
  final String unknownCaller;
  final String lockScreenTitle;
  final String lockScreenBody;
  final String allow;

  /// The button on the message that asks to allow the microphone.
  final String openSettings;
  final String notNow;

  /// Formats [endedSubtitle], substituting `{name}` with the contact's first
  /// name (falling back to the full trimmed name).
  String formatEndedSubtitle(String fullName) {
    if (endedSubtitle.isEmpty) return '';
    final trimmed = fullName.trim();
    final firstName =
        trimmed.isEmpty ? '' : trimmed.split(RegExp(r'\s+')).first;
    return endedSubtitle.replaceAll('{name}', firstName).trim();
  }

  /// The words of the call screens in Arabic.
  static const CallLabels arabic = arabicCallLabels;

  /// The labels for a saved language code (`ar` gives Arabic).
  static CallLabels forLanguage(String? code, {String appName = ''}) =>
      (code == 'ar' ? arabic : const CallLabels()).copyWith(appName: appName);

  /// Same words with [appName] set.
  CallLabels withAppName(String appName) => copyWith(appName: appName);

  CallLabels copyWith({
    String? appName,
    String? privateCall,
    String? voiceCall,
    String? videoCall,
    String? contactRole,
    String? incomingCall,
    String? incomingPrompt,
    String? incomingSafetyHint,
    String? calling,
    String? outgoingHint,
    String? accept,
    String? decline,
    String? cancel,
    String? end,
    String? mute,
    String? unmute,
    String? speaker,
    String? keypad,
    String? hideKeypad,
    String? camera,
    String? flipCamera,
    String? callEnded,
    String? endedTitle,
    String? endedSubtitle,
    String? callAgain,
    String? close,
    String? connecting,
    String? connectingVideo,
    String? reconnecting,
    String? cameraOff,
    String? connectionError,
    String? retry,
    String? missedCall,
    String? unknownCaller,
    String? lockScreenTitle,
    String? lockScreenBody,
    String? allow,
    String? openSettings,
    String? notNow,
  }) {
    return CallLabels(
      appName: appName ?? this.appName,
      privateCall: privateCall ?? this.privateCall,
      voiceCall: voiceCall ?? this.voiceCall,
      videoCall: videoCall ?? this.videoCall,
      contactRole: contactRole ?? this.contactRole,
      incomingCall: incomingCall ?? this.incomingCall,
      incomingPrompt: incomingPrompt ?? this.incomingPrompt,
      incomingSafetyHint: incomingSafetyHint ?? this.incomingSafetyHint,
      calling: calling ?? this.calling,
      outgoingHint: outgoingHint ?? this.outgoingHint,
      accept: accept ?? this.accept,
      decline: decline ?? this.decline,
      cancel: cancel ?? this.cancel,
      end: end ?? this.end,
      mute: mute ?? this.mute,
      unmute: unmute ?? this.unmute,
      speaker: speaker ?? this.speaker,
      keypad: keypad ?? this.keypad,
      hideKeypad: hideKeypad ?? this.hideKeypad,
      camera: camera ?? this.camera,
      flipCamera: flipCamera ?? this.flipCamera,
      callEnded: callEnded ?? this.callEnded,
      endedTitle: endedTitle ?? this.endedTitle,
      endedSubtitle: endedSubtitle ?? this.endedSubtitle,
      callAgain: callAgain ?? this.callAgain,
      close: close ?? this.close,
      connecting: connecting ?? this.connecting,
      connectingVideo: connectingVideo ?? this.connectingVideo,
      reconnecting: reconnecting ?? this.reconnecting,
      cameraOff: cameraOff ?? this.cameraOff,
      connectionError: connectionError ?? this.connectionError,
      retry: retry ?? this.retry,
      missedCall: missedCall ?? this.missedCall,
      unknownCaller: unknownCaller ?? this.unknownCaller,
      lockScreenTitle: lockScreenTitle ?? this.lockScreenTitle,
      lockScreenBody: lockScreenBody ?? this.lockScreenBody,
      allow: allow ?? this.allow,
      openSettings: openSettings ?? this.openSettings,
      notNow: notNow ?? this.notNow,
    );
  }

  /// Read every time a call screen builds, so a language change is picked up.
  /// Set from `Callora.initialize(labelsProvider: ...)`.
  static CallLabels Function() provider = () => const CallLabels();

  static CallLabels get current => provider();
}
