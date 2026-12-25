/// Object config for iOS.
class IOSParams {
  /// App's Icon. using for display inside Callkit(iOS)
  final String? iconName;

  /// Type handle call `generic`, `number`, `email`
  final String? handleType;
  final bool? supportsVideo;
  final int? maximumCallGroups;
  final int? maximumCallsPerCallGroup;
  final String? audioSessionMode;
  final bool? audioSessionActive;
  final double? audioSessionPreferredSampleRate;
  final double? audioSessionPreferredIOBufferDuration;
  final bool? configureAudioSession;
  final bool? supportsDTMF;
  final bool? supportsHolding;
  final bool? supportsGrouping;
  final bool? supportsUngrouping;

  /// Add file to root project xcode /ios/Runner/Ringtone.caf and Copy Bundle Resources(Build Phases) -> value: "Ringtone.caf"
  final String? ringtonePath;

  const IOSParams({
    this.iconName,
    this.handleType,
    this.supportsVideo,
    this.maximumCallGroups,
    this.maximumCallsPerCallGroup,
    this.audioSessionMode,
    this.audioSessionActive,
    this.audioSessionPreferredSampleRate,
    this.audioSessionPreferredIOBufferDuration,
    this.configureAudioSession,
    this.supportsDTMF,
    this.supportsHolding,
    this.supportsGrouping,
    this.supportsUngrouping,
    this.ringtonePath,
  });

  /// إنشاء كائن IOSParams من JSON
  factory IOSParams.fromJson(Map<String, dynamic> json) {
    return IOSParams(
      iconName: json['iconName'] as String?,
      handleType: json['handleType'] as String?,
      supportsVideo: json['supportsVideo'] as bool?,
      maximumCallGroups: json['maximumCallGroups'] as int?,
      maximumCallsPerCallGroup: json['maximumCallsPerCallGroup'] as int?,
      audioSessionMode: json['audioSessionMode'] as String?,
      audioSessionActive: json['audioSessionActive'] as bool?,
      audioSessionPreferredSampleRate:
          (json['audioSessionPreferredSampleRate'] as num?)?.toDouble(),
      audioSessionPreferredIOBufferDuration:
          (json['audioSessionPreferredIOBufferDuration'] as num?)?.toDouble(),
      configureAudioSession: json['configureAudioSession'] as bool?,
      supportsDTMF: json['supportsDTMF'] as bool?,
      supportsHolding: json['supportsHolding'] as bool?,
      supportsGrouping: json['supportsGrouping'] as bool?,
      supportsUngrouping: json['supportsUngrouping'] as bool?,
      ringtonePath: json['ringtonePath'] as String?,
    );
  }

  /// تحويل كائن IOSParams إلى JSON
  Map<String, dynamic> toJson() {
    return {
      'iconName': iconName,
      'handleType': handleType,
      'supportsVideo': supportsVideo,
      'maximumCallGroups': maximumCallGroups,
      'maximumCallsPerCallGroup': maximumCallsPerCallGroup,
      'audioSessionMode': audioSessionMode,
      'audioSessionActive': audioSessionActive,
      'audioSessionPreferredSampleRate': audioSessionPreferredSampleRate,
      'audioSessionPreferredIOBufferDuration':
          audioSessionPreferredIOBufferDuration,
      'configureAudioSession': configureAudioSession,
      'supportsDTMF': supportsDTMF,
      'supportsHolding': supportsHolding,
      'supportsGrouping': supportsGrouping,
      'supportsUngrouping': supportsUngrouping,
      'ringtonePath': ringtonePath,
    };
  }
}
