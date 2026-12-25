import 'dart:io';
import 'dart:typed_data';

import 'package:callora/src/audio_manger.dart';
import 'package:flutter_test/flutter_test.dart';

/// What the header of a WAV file says.
({int channels, int rate, int bits, double seconds}) _wav(String path) {
  final bytes = File(path).readAsBytesSync();
  final data = ByteData.sublistView(bytes);
  expect(String.fromCharCodes(bytes.sublist(0, 4)), 'RIFF', reason: path);
  expect(String.fromCharCodes(bytes.sublist(8, 12)), 'WAVE', reason: path);
  final channels = data.getUint16(22, Endian.little);
  final rate = data.getUint32(24, Endian.little);
  final bits = data.getUint16(34, Endian.little);
  final size = data.getUint32(40, Endian.little);
  return (
    channels: channels,
    rate: rate,
    bits: bits,
    seconds: size / (rate * channels * bits / 8),
  );
}

void main() {
  test('the sounds the code plays are in the package', () {
    for (final path in [
      CallSounds.defaultRingtone,
      CallSounds.defaultRingback
    ]) {
      expect(File(path).existsSync(), isTrue, reason: path);
    }
  });

  test('the missed-call sound is a short 16-bit WAV', () {
    for (final path in [
      'android/src/main/res/raw/callora_missed.wav',
    ]) {
      final wav = _wav(path);
      expect(wav.bits, 16, reason: path);
      expect(wav.channels, 1, reason: path);
      expect(wav.rate, 44100, reason: path);
      expect(wav.seconds, inInclusiveRange(1, 10), reason: path);
    }
  });

  test('the native ringtone is the same sound as the Flutter one', () {
    expect(
      File('android/src/main/res/raw/callora_ringtone.mp3').readAsBytesSync(),
      File(CallSounds.defaultRingtone).readAsBytesSync(),
    );
  });

  test('the resource shrinker is told to keep the sounds found by name', () {
    final keep = File('android/src/main/res/raw/keep.xml').readAsStringSync();
    expect(keep, contains('@raw/callora_ringtone'));
    expect(keep, contains('@raw/callora_missed'));
  });

  test('the sounds named by the native code exist', () {
    final kotlin = File(
            'android/src/main/kotlin/com/alam/callora/call/CallkitRingPlayer.kt')
        .readAsStringSync();
    final notifications = File(
            'android/src/main/kotlin/com/alam/callora/call/CallkitNotificationManager.kt')
        .readAsStringSync();
    expect(kotlin, contains('"callora_ringtone"'));
    expect(notifications, contains('"callora_missed"'));
    expect(kotlin, isNot(contains('"ringtone_default"')));
  });

  test('no sound of unknown origin is left', () {
    final found = Directory('.')
        .listSync(recursive: true)
        .whereType<File>()
        .map((f) => f.path.replaceAll('\\', '/'))
        .where((p) =>
            !p.contains('/build/') &&
            !p.contains('/.dart_tool/') &&
            !p.contains('/tool/sounds/out/') &&
            // Local test sounds of the example: not kept in git (ignored there).
            !p.contains('/example/assets/sounds/') &&
            !p.endsWith(
                '/example/android/app/src/main/res/raw/callora_ringtone.mp3') &&
            // The package's own ringtone and caller tone.
            p != './assets/sounds/callora_ring.mp3' &&
            p != './assets/sounds/callora_ringback.mp3' &&
            p != './android/src/main/res/raw/callora_ringtone.mp3' &&
            // The same ringtone as CAF, for an iOS app to copy (README, 3.7).
            p != './ios/ringtone.caf' &&
            RegExp(r'\.(mp3|ogg|m4a|aac|caf|aiff?)$').hasMatch(p))
        .toList();
    expect(found, isEmpty);
  });

  group('an app can play its own sounds', () {
    tearDown(CallSounds.reset);

    test('the package sounds play until the app says otherwise', () {
      expect(CallSounds.ringtone, CallSounds.defaultRingtone);
      expect(CallSounds.ringtonePackage, 'callora');
      expect(CallSounds.ringback, CallSounds.defaultRingback);
      expect(CallSounds.ringbackPackage, 'callora');
    });

    test('an asset of the app replaces one sound and leaves the other', () {
      CallSounds.configure(ringtoneAsset: 'assets/sounds/mine.mp3');
      expect(CallSounds.ringtone, 'assets/sounds/mine.mp3');
      // It is the app's own asset, not one of the package.
      expect(CallSounds.ringtonePackage, isNull);
      expect(CallSounds.ringback, CallSounds.defaultRingback);
      expect(CallSounds.ringbackPackage, 'callora');
    });

    test('both can be replaced, and reset brings the package sounds back', () {
      CallSounds.configure(ringtoneAsset: 'a.mp3', ringbackAsset: 'b.mp3');
      expect([CallSounds.ringtone, CallSounds.ringback], ['a.mp3', 'b.mp3']);
      CallSounds.reset();
      expect(CallSounds.ringtone, CallSounds.defaultRingtone);
      expect(CallSounds.ringback, CallSounds.defaultRingback);
    });

    test('configuring with nothing changes nothing', () {
      CallSounds.configure();
      expect(CallSounds.ringtone, CallSounds.defaultRingtone);
      expect(CallSounds.ringbackPackage, 'callora');
    });
  });

  test(
      'the ring inside the app is played on the ring stream, the caller tone on the call stream',
      () {
    final source = File('lib/src/audio_manger.dart').readAsStringSync();
    // On the media stream the ring followed the volume of the music.
    expect(source, contains('AndroidAudioUsage.notificationRingtone'));
    expect(source, contains('AndroidAudioUsage.voiceCommunicationSignalling'));
    expect(source, contains('setAndroidAudioAttributes(usage)'));
    // The shared audio session must not override them with the media ones.
    expect(source, contains('androidApplyAudioAttributes: false'));
    // The attributes are set before the sound is loaded.
    expect(source.indexOf('setAndroidAudioAttributes(usage)'),
        lessThan(source.indexOf('setAsset(asset')));
  });
}
