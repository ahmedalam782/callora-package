import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

void requestNotificationPermission() async {
  final plugin = FlutterLocalNotificationsPlugin();
  final status = await plugin
      .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>()
      ?.requestNotificationsPermission();
  final statusIos = await plugin
      .resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>()
      ?.requestPermissions(alert: true, badge: true, sound: true);
  debugPrint(
      'androidPermissionStatus: $status, iosPermissionStatus: $statusIos');
}
