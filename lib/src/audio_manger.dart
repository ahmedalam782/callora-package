import 'package:material_ui/material_ui.dart';
import 'package:audio_session/audio_session.dart'
    show AndroidAudioAttributes, AndroidAudioUsage, AndroidAudioContentType;
import 'package:just_audio/just_audio.dart';

/// The sounds of a call. Both loop until stopped. The package comes with its
/// own; an app can play its own instead with [configure].
class CallSounds {
  const CallSounds._();

  /// The package's ringtone: what the person being called hears.
  static const defaultRingtone = 'assets/sounds/callora_ring.mp3';

  /// The package's tone: what the caller hears while the other phone rings.
  static const defaultRingback = 'assets/sounds/callora_ringback.mp3';

  static String _ringtone = defaultRingtone;
  static String? _ringtonePackage = 'callora';
  static String _ringback = defaultRingback;
  static String? _ringbackPackage = 'callora';

  /// The asset played while a call rings on this phone, inside the app.
  static String get ringtone => _ringtone;
  static String? get ringtonePackage => _ringtonePackage;

  /// The asset the caller hears.
  static String get ringback => _ringback;
  static String? get ringbackPackage => _ringbackPackage;

  /// Plays the app's own sounds: each is an asset declared in the app's own
  /// `pubspec.yaml` (`mp3`, `wav` or `ogg`). It loops until the ring ends, so a
  /// file with a short silence at its end sounds best. A sound left null keeps
  /// the one it has. The ring of a closed app is not played from here: for
  /// that, put a file named `callora_ringtone` in the app's `res/raw`.
  static void configure({String? ringtoneAsset, String? ringbackAsset}) {
    if (ringtoneAsset != null) {
      _ringtone = ringtoneAsset;
      _ringtonePackage = null;
    }
    if (ringbackAsset != null) {
      _ringback = ringbackAsset;
      _ringbackPackage = null;
    }
  }

  /// Back to the package's own sounds.
  static void reset() {
    _ringtone = defaultRingtone;
    _ringtonePackage = 'callora';
    _ringback = defaultRingback;
    _ringbackPackage = 'callora';
  }
}

class AudioManager {
  /// The phone's shared audio-session settings are not applied to this player:
  /// they would replace the ring's own attributes (below) with the media ones.
  final AudioPlayer _player = AudioPlayer(androidApplyAudioAttributes: false);

  /// The ring of a call is played on the ring stream, not the media one, so it
  /// follows the phone's ring volume and silent mode like any phone call. The
  /// default (media) made it as loud as the music, or silent when the music was.
  static const _ringtoneUsage = AndroidAudioAttributes(
    contentType: AndroidAudioContentType.sonification,
    usage: AndroidAudioUsage.notificationRingtone,
  );

  /// What the caller hears is a call tone: it follows the call volume.
  static const _ringbackUsage = AndroidAudioAttributes(
    contentType: AndroidAudioContentType.speech,
    usage: AndroidAudioUsage.voiceCommunicationSignalling,
  );

  Future<void> playRingtone() => _play(CallSounds.ringtone,
      CallSounds.ringtonePackage, 'ringtone', _ringtoneUsage);

  Future<void> playRingback() => _play(CallSounds.ringback,
      CallSounds.ringbackPackage, 'ringback', _ringbackUsage);

  Future<void> _play(String asset, String? package, String what,
      AndroidAudioAttributes usage) async {
    try {
      await _player.setAndroidAudioAttributes(usage);
      await _player.setAsset(asset, package: package);
      await _player.setLoopMode(LoopMode.one);
      _player.play();
    } catch (e) {
      debugPrint("Error playing $what: $e");
    }
  }

  Future<void> stopRingtone() async {
    try {
      await _player.stop();
    } catch (e) {
      debugPrint("Error stopping ringtone: $e");
    }
  }

  bool _disposed = false;

  /// Stops the ringtone and releases the player. Call before the call audio
  /// starts: a player left open keeps its own audio setup, which can fight
  /// the call's (echo, delay, a tail of the ringtone over the voice).
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    try {
      await _player.stop();
      await _player.dispose();
    } catch (e) {
      debugPrint("Error disposing ringtone player: $e");
    }
  }
}
