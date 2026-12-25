import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

String _read(String path) => File(path).readAsStringSync();

Set<String> _names(String xml) => RegExp(r'<color name="([a-z_]+)"')
    .allMatches(xml)
    .map((m) => m.group(1)!)
    .toSet();

void main() {
  const res = 'android/src/main/res';

  test('the dark colours replace exactly the light ones that need it', () {
    final light = _names(_read('$res/values/colors.xml'));
    final dark = _names(_read('$res/values-night/colors.xml'));
    expect(dark, {'call_bg', 'call_card', 'call_text', 'call_muted'});
    expect(light.containsAll(dark), isTrue);
  });

  test('the native ring screen uses the page colours, not fixed white', () {
    final layout = _read('$res/layout/activity_callkit_incoming.xml');
    expect(layout, isNot(contains('android:textColor="#FFFFFF"')));
    expect(layout, isNot(contains('android:textColor="#B3FFFFFF"')));
    expect(layout, contains('@color/call_text'));
    // The buttons say what they do.
    expect(layout, contains('android:id="@+id/tvAccept"'));
    expect(
        RegExp(r'android:id="@\+id/tvAccept"[^>]*android:visibility="gone"')
            .hasMatch(layout),
        isFalse);
  });

  test('every colour and drawable the layout names exists', () {
    final layout = _read('$res/layout/activity_callkit_incoming.xml');
    final colors = _names(_read('$res/values/colors.xml'));
    for (final m in RegExp(r'@color/([a-z_]+)').allMatches(layout)) {
      expect(colors, contains(m.group(1)), reason: m.group(0));
    }
    for (final m in RegExp(r'@drawable/([a-z_]+)').allMatches(layout)) {
      // A drawable is a file of that name in any drawable folder, whatever
      // its type (xml, png).
      final stem = m.group(1)!;
      final found = Directory(res)
          .listSync()
          .where((d) => d.path.contains('drawable'))
          .any((d) => Directory(d.path)
              .listSync()
              .any((f) => f.uri.pathSegments.last.startsWith('$stem.')));
      expect(found, isTrue, reason: m.group(0));
    }
  });

  test('the ring and the waves have ids so the activity can paint them', () {
    final layout = _read('$res/layout/activity_callkit_incoming.xml');
    final kotlin = _read(
        'android/src/main/kotlin/com/alam/callora/call/CallkitIncomingActivity.kt');
    for (final id in ['ringAvatar', 'viewPulse1', 'viewPulse2']) {
      expect(layout, contains('@+id/$id'));
      expect(kotlin, contains('R.id.$id'));
    }
  });

  group('the call notification', () {
    const layouts = [
      'layout_custom_notification.xml',
      'layout_custom_small_notification.xml',
      'layout_custom_small_ex_notification.xml',
    ];

    test('puts the contact picture before the name, as a visible round picture',
        () {
      for (final name in layouts) {
        final xml = _read('$res/layout/$name');
        expect(xml.indexOf('@+id/ivAvatar'),
            lessThan(xml.indexOf('@+id/tvNameCaller')),
            reason: name);
        // The banner card and the compact card size their picture themselves.
        if (name == 'layout_custom_notification.xml' ||
            name == 'layout_custom_miss_notification.xml') {
          expect(xml, contains('@dimen/call_avatar_size'), reason: name);
        }
        expect(xml, isNot(contains('android:visibility="invisible"')),
            reason: name);
        // The compact card has its own, smaller pill buttons.
        if (name == 'layout_custom_notification.xml') {
          expect(xml, contains('@dimen/call_button_height'), reason: name);
        }
      }
    });

    test('has the sizes it names', () {
      final dimens = _read('$res/values/dimens.xml');
      expect(dimens, contains('name="call_avatar_size"'));
      expect(dimens, contains('name="call_button_height"'));
    });

    test(
        'uses the design card below Android 12 and the system call style above',
        () {
      final kotlin = _read(
          'android/src/main/kotlin/com/alam/callora/call/CallkitNotificationManager.kt');
      expect(kotlin, contains('Build.VERSION_CODES.S'));
      expect(kotlin, contains('val useCustom ='));
      expect(kotlin, contains('NotificationCompat.CallStyle.forIncomingCall'));
      // The picture of a contact with no photo is made of the initials, in the accent.
      expect(kotlin, contains('initialsBitmap('));
      expect(kotlin, contains('setLargeIcon('));
    });

    test('draws the notification layouts with no fixed colour for the text',
        () {
      for (final name in layouts) {
        final xml = _read('$res/layout/$name');
        // The card is light on some phones and dark on others.
        expect(xml, isNot(contains('android:textColor="#000000"')),
            reason: name);
      }
    });
  });

  test('the notification shows what the call is under the name', () {
    final kotlin = _read(
        'android/src/main/kotlin/com/alam/callora/call/CallkitNotificationManager.kt');
    expect(kotlin, contains('R.id.tvNumber, handle'));
  });

  group('the notifications follow the design', () {
    final layouts = [
      'layout_custom_notification.xml',
      'layout_custom_small_notification.xml',
      'layout_custom_small_ex_notification.xml',
      'layout_custom_miss_notification.xml',
    ];

    test('the name is bold and the line under it is regular', () {
      for (final name in layouts) {
        final xml = _read('$res/layout/$name');
        final nameTag =
            RegExp(r'android:id="@\+id/tvNameCaller"[^>]*>', dotAll: true)
                .firstMatch(xml)!
                .group(0)!;
        expect(nameTag, contains('android:textStyle="bold"'), reason: name);
        expect(nameTag, contains('android:textSize="16sp"'), reason: name);
      }
    });

    test('the pill buttons have text only', () {
      for (final name in [
        'layout_custom_notification.xml',
        'layout_custom_small_notification.xml'
      ]) {
        final xml = _read('$res/layout/$name');
        for (final icon in ['ic_decline', 'ic_accept']) {
          // The banner card has no icon in its buttons at all; the other hides it.
          final tag = RegExp('<ImageView[^>]*$icon[^>]*>', dotAll: true)
              .firstMatch(xml)
              ?.group(0);
          if (tag != null) {
            expect(tag, contains('android:visibility="gone"'),
                reason: '$name $icon');
          }
        }
      }
    });

    test(
        'the missed call is a card of the design below Android 12, with the picture first',
        () {
      final kotlin = _read(
          'android/src/main/kotlin/com/alam/callora/call/CallkitNotificationManager.kt');
      final missed =
          kotlin.substring(kotlin.indexOf('fun showMissCallNotification'));
      expect(missed, contains('SDK_INT < Build.VERSION_CODES.S'));
      expect(missed, contains('layout_custom_miss_notification'));
      expect(missed, contains('initialsBitmap('));
      final xml = _read('$res/layout/layout_custom_miss_notification.xml');
      expect(xml.indexOf('@+id/ivAvatar'),
          lessThan(xml.indexOf('@+id/tvNameCaller')));
      // With no button there is no empty row under the name.
      expect(xml, contains('@+id/llCallbackRow'));
      expect(missed, contains('R.id.llCallbackRow'));
    });

    test('the shade gets the compact card and the banner the full one', () {
      final kotlin = _read(
          'android/src/main/kotlin/com/alam/callora/call/CallkitNotificationManager.kt');
      expect(kotlin, contains('setCustomContentView(notificationSmallViews)'));
      expect(kotlin,
          contains('setCustomHeadsUpContentView(notificationSmallViews)'));
      expect(kotlin, contains('setCustomBigContentView(notificationViews)'));
    });
  });

  test('the compact card is one row with text pill buttons', () {
    final xml = _read(
        'android/src/main/res/layout/layout_custom_small_ex_notification.xml');
    // Both buttons say what they do (the text is not hidden).
    for (final id in ['tvDecline', 'tvAccept']) {
      final tag = RegExp('android:id="@[+]id/$id"[^>]*>', dotAll: true)
          .firstMatch(xml)!
          .group(0)!;
      expect(tag, isNot(contains('android:visibility="gone"')), reason: id);
    }
    // Picture, name and the two buttons are side by side: one horizontal row.
    expect(
        RegExp(r'<LinearLayout[^>]*android:orientation="horizontal"')
            .hasMatch(xml.substring(0, 700)),
        isTrue);
    expect(
        xml.indexOf('@+id/ivAvatar'), lessThan(xml.indexOf('@+id/llDecline')));
  });

  test(
      'the banner card stacks the buttons under the name and fits the height Android 9 gives it',
      () {
    final xml = _read(
        'android/src/main/res/layout/layout_custom_small_notification.xml');
    // The buttons are in a row below the row of the picture and the name.
    expect(
        xml.indexOf('@+id/ivAvatar'), lessThan(xml.indexOf('@+id/llDecline')));
    final heights = RegExp(r'android:layout_height="(\d+)dp"')
        .allMatches(xml)
        .map((m) => int.parse(m.group(1)!))
        .toList();
    final margin = int.parse(RegExp(r'android:layout_marginTop="(\d+)dp"')
        .allMatches(xml)
        .map((m) => m.group(1)!)
        .reduce((a, b) => int.parse(a) > int.parse(b) ? a : b));
    // Row of the picture and name (36), the space (6), the buttons (32): the card
    // is cut off below 74dp, so a taller one hides the bottom of the buttons.
    final rows = heights.where((h) => h >= 30).toList();
    expect(rows.length,
        greaterThanOrEqualTo(3)); // the row, the picture, the buttons
    expect(36 + margin + 32, lessThanOrEqualTo(74));
    expect(xml, contains('android:layout_height="36dp"'));
    expect(xml, contains('android:layout_height="32dp"'));
  });

  test('the notification cards use only views a notification may inflate', () {
    // RemoteViews knows only these. Any other view (Space, View, Button...) makes
    // the whole notification disappear, as the compact card did with a Space.
    const allowed = {
      'LinearLayout',
      'FrameLayout',
      'RelativeLayout',
      'GridLayout',
      'TextView',
      'ImageView',
      'ImageButton',
      'Button',
      'ProgressBar',
      'Chronometer',
      'TextClock',
      'AnalogClock',
      'ViewFlipper',
      'ListView',
      'GridView',
      'StackView',
      'AdapterViewFlipper',
      'ViewStub',
    };
    final dir = Directory('android/src/main/res/layout');
    final cards =
        dir.listSync().where((f) => f.path.contains('layout_custom_')).toList();
    expect(cards, isNotEmpty);
    for (final file in cards) {
      final xml = File(file.path).readAsStringSync();
      for (final m in RegExp(r'<([A-Za-z.]+)[\s>/]').allMatches(xml)) {
        final tag = m.group(1)!;
        if (tag.startsWith('!')) continue;
        expect(allowed, contains(tag), reason: '${file.path}: <$tag>');
      }
    }
  });

  group('the ring when the app is in the background', () {
    const kt = 'android/src/main/kotlin/com/alam/callora';

    test(
        'the receiver rings from inside the app when Android refuses the service',
        () {
      final receiver = _read('$kt/call/CallkitIncomingBroadcastReceiver.kt');
      final start =
          receiver.indexOf('context.startService(soundPlayerServiceIntent)');
      expect(start, greaterThan(0));
      // The start is inside a try, and the catch falls back to the shared player.
      final after = receiver.substring(start, start + 500);
      expect(after, contains('catch'));
      expect(after, contains('CallkitRingPlayer.startShared(context, data)'));
    });

    test(
        'every way of ending the ring ends both the service and the shared player',
        () {
      for (final file in [
        '$kt/call/CallkitIncomingBroadcastReceiver.kt',
        '$kt/CalloraPlugin.kt'
      ]) {
        final source = _read(file);
        expect(
            source,
            isNot(contains(
                'stopService(Intent(context, CallkitSoundPlayerService')),
            reason: file);
        expect(source, contains('CallkitRingPlayer.stopAll('), reason: file);
      }
      final player = _read('$kt/call/CallkitRingPlayer.kt');
      expect(
          player,
          contains(
              'context.stopService(Intent(context, CallkitSoundPlayerService::class.java))'));
      expect(player, contains('stopShared()'));
    });

    test(
        'the service only starts the player, so the two cannot ring differently',
        () {
      final service = _read('$kt/call/CallkitSoundPlayerService.kt');
      expect(service, contains('CallkitRingPlayer('));
      expect(service, isNot(contains('MediaPlayer')));
      final player = _read('$kt/call/CallkitRingPlayer.kt');
      expect(player, contains('MediaPlayer()'));
      expect(player, contains('"callora_ringtone"'));
      expect(player, contains('isLooping = true'));
    });

    test('clearing the notification of a ringing call puts it back', () {
      final notifications = _read('$kt/call/CallkitNotificationManager.kt');
      final receiver = _read('$kt/call/CallkitIncomingBroadcastReceiver.kt');
      // It counted as a timeout (the ring stopped, the caller kept ringing) and
      // then as a decline: the call must stay as it is.
      expect(notifications,
          contains('setDeleteIntent(getNotificationClearedPendingIntent('));
      expect(notifications, isNot(contains('getTimeOutPendingIntent')));
      final branch = receiver.substring(
          receiver.indexOf('ACTION_CALL_NOTIFICATION_CLEARED}" ->'),
          receiver.indexOf('ACTION_CALL_CALLBACK}" ->'));
      expect(branch, contains('showIncomingNotification(data)'));
      expect(branch, isNot(contains('stopAll')));
      expect(branch, isNot(contains('sendEventFlutter')));
    });

    test('the R8 rules travel with the package, an app needs none', () {
      final gradle = _read('android/build.gradle');
      expect(gradle, contains("consumerProguardFiles 'consumer-rules.pro'"));
      final rules = _read('android/consumer-rules.pro');
      expect(rules, contains('-keep class com.alam.callora.** { *; }'));
      expect(rules, contains('-keep class com.fasterxml.jackson.** { *; }'));
      // The first release build of a fresh app failed on these.
      expect(rules, contains('-dontwarn org.conscrypt.**'));
    });
  });
}
