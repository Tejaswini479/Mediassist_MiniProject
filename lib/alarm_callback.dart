import 'dart:convert';
import 'package:flutter/widgets.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

@pragma('vm:entry-point')
Future<void> medicineAlarmCallback(int id, Map<String, dynamic> params) async {
  WidgetsFlutterBinding.ensureInitialized();

  final notifications = FlutterLocalNotificationsPlugin();

  const settings = InitializationSettings(
    android: AndroidInitializationSettings('@mipmap/ic_launcher'),
  );

  await notifications.initialize(settings);

  final medicineDocId = (params['medicineDocId'] ?? '').toString();
  final medicineName = (params['medicineName'] ?? 'Medicine').toString();
  final medicineTime = (params['medicineTime'] ?? '').toString();

  final payload = jsonEncode({
    'medicineDocId': medicineDocId,
    'medicineName': medicineName,
    'medicineTime': medicineTime,
  });

  await notifications.show(
    id,
    'Medicine Reminder',
    'Time to take $medicineName at $medicineTime',
    const NotificationDetails(
      android: AndroidNotificationDetails(
        'med_channel_alarm_v4',
        'Medicine Reminder',
        channelDescription: 'Reminds to take medicine',
        importance: Importance.max,
        priority: Priority.high,
        category: AndroidNotificationCategory.alarm,
        fullScreenIntent: true,
        playSound: true,
        sound: RawResourceAndroidNotificationSound('alarm'),
      ),
    ),
    payload: payload,
  );
}