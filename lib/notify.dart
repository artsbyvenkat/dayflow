import 'dart:io';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Native notifications on Android and Windows.
class Notifier {
  final _p = FlutterLocalNotificationsPlugin();
  bool _ok = false;
  int _id = 0;

  Future<void> init() async {
    try {
      await _p.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
          windows: WindowsInitializationSettings(appName: 'DAYFLOW', appUserModelId: 'App.Dayflow.Desktop', guid: '6f1c2d6e-8d1a-4c3b-9a55-3b7d2f0e9c41'),
        ),
      );
      if (Platform.isAndroid) {
        await _p.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()?.requestNotificationsPermission();
      }
      _ok = true;
    } catch (_) {
      _ok = false;
    }
  }

  /// priority: critical, important or info. Info goes to history only.
  Future<void> show(String title, String body, {String priority = 'important'}) async {
    if (!_ok || priority == 'info') return;
    await _p.show(
      id: _id++,
      title: title,
      body: body,
      notificationDetails: NotificationDetails(
        android: AndroidNotificationDetails(
          priority == 'critical' ? 'critical' : 'schedule',
          priority == 'critical' ? 'Deadlines and payments' : 'Schedule and focus',
          importance: priority == 'critical' ? Importance.max : Importance.high,
          priority: Priority.high,
        ),
        windows: const WindowsNotificationDetails(),
      ),
    );
  }
}
