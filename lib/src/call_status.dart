/// Enum representing the different statuses of a call.
enum CallStatus { incoming, ended, rejected, accepted }

/// Enum representing the different types of a call.
enum CallType {
  audio,
  video,

  /// Starts as a voice call; either side may turn its camera on.
  audioVideo;

  /// The name the call server and the pushes use.
  String get wire => switch (this) {
        audio => 'voice',
        video => 'video',
        audioVideo => 'voice_video',
      };

  static CallType fromWire(String? wire) =>
      values.firstWhere((type) => type.wire == wire, orElse: () => audio);
}
