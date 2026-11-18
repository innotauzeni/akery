import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Local notifications (work fully offline).
class NotificationService {
  static final _plugin = FlutterLocalNotificationsPlugin();

  /// Bumped each time the owner taps a notification while the app is running.
  static final ValueNotifier<int> tapped = ValueNotifier(0);

  /// True if the app was started by tapping a notification.
  static bool launchedFromNotification = false;

  static const _channel = AndroidNotificationDetails(
    'overdue_daily',
    'Overdue payments',
    channelDescription: 'Daily reminder about customers who are overdue',
    importance: Importance.high,
    priority: Priority.high,
  );

  /// Safe to call from the UI isolate or a background isolate.
  static Future<void> init() async {
    await _plugin.initialize(
      settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher')),
      onDidReceiveNotificationResponse: (_) => tapped.value++,
    );
  }

  static Future<void> checkLaunch() async {
    final d = await _plugin.getNotificationAppLaunchDetails();
    launchedFromNotification = d?.didNotificationLaunchApp ?? false;
  }

  /// Android 13+ asks the user once.
  static Future<bool> requestPermission() async {
    final android =
        _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    return (await android?.requestNotificationsPermission()) ?? true;
  }

  static String overdueText(int count) => count == 1
      ? '1 customer is overdue – tap to remind'
      : '$count customers are overdue – tap to remind';

  static Future<void> showOverdue(int count) => _plugin.show(
        id: 1,
        title: 'Overdue payments',
        body: overdueText(count),
        notificationDetails: const NotificationDetails(android: _channel),
        payload: 'overdue',
      );
}
