import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:android_alarm_manager_plus/android_alarm_manager_plus.dart';
// ✅ Added missing Firestore import
import 'package:cloud_firestore/cloud_firestore.dart'; 
import 'reminder_screen.dart';
import 'alarm_callback.dart';

class NotificationService {
  static final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();

  static GlobalKey<NavigatorState>? _navigatorKey;

  static Future<void> init(GlobalKey<NavigatorState> navigatorKey) async {
    _navigatorKey = navigatorKey;

    const AndroidInitializationSettings androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');

    const InitializationSettings settings =
        InitializationSettings(android: androidSettings);

    await _notifications.initialize(
      settings,
      onDidReceiveNotificationResponse: (details) async {
        if (details.payload == null || _navigatorKey == null) return;

        final data = jsonDecode(details.payload!);
        final medicineName = (data['medicineName'] ?? 'Medicine').toString();
        final medicineDocId = (data['medicineDocId'] ?? '').toString();
        final medicineTime = (data['medicineTime'] ?? '').toString();

        _navigatorKey!.currentState?.push(
          MaterialPageRoute(
            builder: (_) => ReminderScreen(
              medicineId: medicineDocId,
              medicineName: medicineName,
              medicineTime: medicineTime,
            ),
          ),
        );
      },
    );

    final androidImplementation =
        _notifications.resolvePlatformSpecificImplementation<
            AndroidFlutterLocalNotificationsPlugin>();

    await androidImplementation?.requestNotificationsPermission();
    await androidImplementation?.requestExactAlarmsPermission();
    await androidImplementation?.requestFullScreenIntentPermission();
  }

  static Future<void> scheduleAlarmManagerReminder(
    String title,
    String body,
    int hour,
    int minute, {
    required String medicineDocId,
    required String medicineName,
    int? id,
  }) async {
    final now = DateTime.now();

    DateTime scheduledTime = DateTime(
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );

    if (!scheduledTime.isAfter(now)) {
      scheduledTime = scheduledTime.add(const Duration(days: 1));
    }

    final alarmId = id ?? (medicineDocId.hashCode & 0x7fffffff);

    final ok = await AndroidAlarmManager.oneShotAt(
      scheduledTime,
      alarmId,
      medicineAlarmCallback,
      exact: true,
      wakeup: true,
      allowWhileIdle: true,
      alarmClock: true,
      params: {
        'medicineDocId': medicineDocId,
        'medicineName': medicineName,
        'medicineTime': '$hour:${minute.toString().padLeft(2, '0')}',
      },
    );

    debugPrint('AlarmManager scheduled=$ok for $scheduledTime');
  }

  // ✅ Added this missing method to handle specific DateTime scheduling
  static Future<void> scheduleAlarmManagerReminderAt(
    String title,
    String body,
    DateTime scheduledTime, {
    required String medicineDocId,
    required String medicineName,
    int? id,
  }) async {
    final alarmId = id ?? (medicineDocId.hashCode & 0x7fffffff);

    final ok = await AndroidAlarmManager.oneShotAt(
      scheduledTime,
      alarmId,
      medicineAlarmCallback,
      exact: true,
      wakeup: true,
      allowWhileIdle: true,
      alarmClock: true,
      params: {
        'medicineDocId': medicineDocId,
        'medicineName': medicineName,
        'medicineTime': '${scheduledTime.hour}:${scheduledTime.minute.toString().padLeft(2, '0')}',
      },
    );

    debugPrint('AlarmManager scheduled exact date=$ok for $scheduledTime');
  }

  static Future<void> showNotification(String title, String body) async {
    await _notifications.show(
      DateTime.now().millisecondsSinceEpoch.remainder(100000),
      title,
      body,
      const NotificationDetails(
        android: AndroidNotificationDetails(
          'med_channel_alarm_v3',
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
    );
  }

  // ✅ Added the static keyword here
  static Future<void> scheduleNextReminderBasedOnRepeat(
    Map<String, dynamic> data,
    String medicineId,
    String medicineName,
  ) async {
    final repeatType = data['repeatType'] ?? 'daily';

    final int hour = data['hour'] ?? 6;
    final int minute = data['minute'] ?? 10;

    final now = DateTime.now();

    DateTime nextDate = DateTime(
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );

    if (repeatType == 'daily') {
      nextDate = nextDate.add(const Duration(days: 1));
    } else if (repeatType == 'weekdays') {
      final List<dynamic> weekdays = data['weekdays'] ?? [];

      for (int i = 1; i <= 7; i++) {
        final candidate = nextDate.add(Duration(days: i));

        if (weekdays.contains(candidate.weekday)) {
          nextDate = candidate;
          break;
        }
      }
    } else if (repeatType == 'weekly_interval') {
      final int weekInterval = data['weekInterval'] ?? 1;
      nextDate = nextDate.add(Duration(days: 7 * weekInterval));
    } else if (repeatType == 'monthly_interval') {
      final int monthInterval = data['monthInterval'] ?? 1;

      nextDate = DateTime(
        now.year,
        now.month + monthInterval,
        now.day,
        hour,
        minute,
      );
    }

    await FirebaseFirestore.instance.collection('medicines').doc(medicineId).update({
      'nextDueDate': nextDate.toIso8601String(),
    });

    await NotificationService.scheduleAlarmManagerReminderAt(
      "Medicine Reminder",
      "Time to take $medicineName",
      nextDate,
      medicineDocId: medicineId,
      medicineName: medicineName,
    );
  }

  static Future<void> stopAllNotifications() async {
    await _notifications.cancelAll();
  }
}