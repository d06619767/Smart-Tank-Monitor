import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Thin wrapper around flutter_local_notifications so the rest of the
/// app doesn't need to know about plugin initialization details.
class NotificationService {
  NotificationService._internal();
  static final NotificationService instance = NotificationService._internal();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidInit);

    await _plugin.initialize(initSettings);

    // Android 13+ requires runtime notification permission. This is a
    // no-op on older Android versions.
    await _plugin
        .resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();

    _initialized = true;
  }

  Future<void> showLowLevelAlert(int level) async {
    await _show(
      id: 1,
      title: 'Tank Level Low',
      body: 'Water level dropped to $level%. Consider refilling.',
    );
  }

  Future<void> showTankFullAlert() async {
    await _show(
      id: 2,
      title: 'Tank Full',
      body: 'The tank has reached full capacity.',
    );
  }

  Future<void> _show({
    required int id,
    required String title,
    required String body,
  }) async {
    const androidDetails = AndroidNotificationDetails(
      'tank_alerts_channel',
      'Tank Alerts',
      channelDescription: 'Alerts for low water level and tank full events',
      importance: Importance.high,
      priority: Priority.high,
    );
    const details = NotificationDetails(android: androidDetails);
    await _plugin.show(id, title, body, details);
  }
}
