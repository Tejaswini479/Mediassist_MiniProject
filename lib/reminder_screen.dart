import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:audioplayers/audioplayers.dart';

import 'notification_service.dart';

class ReminderScreen extends StatefulWidget {
  final String medicineId;
  final String medicineName;
  final String medicineTime;

  const ReminderScreen({
    super.key,
    required this.medicineId,
    required this.medicineName,
    required this.medicineTime,
  });

  @override
  State<ReminderScreen> createState() => _ReminderScreenState();
}

class _ReminderScreenState extends State<ReminderScreen> {


  // ✅ Audio player
final AudioPlayer audioPlayer = AudioPlayer();

@override
void initState() {
  super.initState();

  debugPrint("Reminder Screen Opened");

  playAlarmSound();
}

Future<void> playAlarmSound() async {
  try {
    debugPrint("Starting alarm");

    await audioPlayer.setReleaseMode(ReleaseMode.loop);

    await audioPlayer.play(
      AssetSource('sounds/alarm.mp3'),
    );

    debugPrint("Alarm started successfully");
  } catch (e) {
    debugPrint("Alarm Error: $e");
  }
}

@override
void dispose() {
  audioPlayer.stop();
  audioPlayer.dispose();
  super.dispose();
}

  // ✅ Stop sound when leaving screen

  // ✅ Schedule next reminder based on repeat type
  Future<void> scheduleNextReminderBasedOnRepeat(
    Map<String, dynamic> data,
    String medicineId,
    String medicineName,
  ) async {

    final repeatType = data['repeatType'] ?? 'daily';

    final int hour = data['hour'] ?? 6;
    final int minute = data['minute'] ?? 10;

    DateTime now = DateTime.now();

    DateTime nextDate =
        DateTime(now.year, now.month, now.day, hour, minute);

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

      nextDate =
          nextDate.add(Duration(days: 7 * weekInterval));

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

    // ✅ Update next due date
    await FirebaseFirestore.instance
        .collection('medicines')
        .doc(medicineId)
        .update({
      'nextDueDate': nextDate.toIso8601String(),
    });

    // ✅ Schedule exact next reminder
    await NotificationService.scheduleAlarmManagerReminderAt(
      "Medicine Reminder",
      "Time to take $medicineName",
      nextDate,
      medicineDocId: medicineId,
      medicineName: medicineName,
    );
  }

  @override
  Widget build(BuildContext context) {

    return Scaffold(
      backgroundColor: Colors.red.shade50,

      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),

            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,

              children: [

                const Icon(
                  Icons.alarm,
                  size: 100,
                  color: Colors.red,
                ),

                const SizedBox(height: 30),

                const Text(
                  "TIME TO TAKE MEDICINE",
                  style: TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),

                const SizedBox(height: 20),

                Text(
                  widget.medicineName,
                  style: const TextStyle(
                    fontSize: 22,
                    color: Colors.black87,
                  ),
                ),

                const SizedBox(height: 10),

                Text(
                  "Scheduled Time: ${widget.medicineTime}",
                  style: const TextStyle(
                    fontSize: 18,
                    color: Colors.black54,
                  ),
                ),

                const SizedBox(height: 40),

                ElevatedButton(

                  onPressed: () async {

                    // ✅ Stop alarm sound immediately
                    await audioPlayer.stop();

                    final docSnap = await FirebaseFirestore.instance
                        .collection('medicines')
                        .doc(widget.medicineId)
                        .get();

                    final data = docSnap.data() ?? {};

                    final currentStock = data['stock'] ?? 0;

                    final dosage =
                        data['dosagePerTake'] ?? 1;

                    // ✅ Update medicine status
                    await FirebaseFirestore.instance
                        .collection('medicines')
                        .doc(widget.medicineId)
                        .update({

                      'taken': true,

                      'lastTakenAt':
                          FieldValue.serverTimestamp(),

                      'lastTakenDate':
                          DateTime.now()
                              .toString()
                              .substring(0, 10),

                      'missedCount': 0,

                      'reminderShownCount': 0,

                      'lastReminderPopupTime': null,

                      'stock':
                          (currentStock - dosage) < 0
                              ? 0
                              : currentStock - dosage,
                    });

                    // ✅ Schedule next reminder
                    await scheduleNextReminderBasedOnRepeat(
                      data,
                      widget.medicineId,
                      widget.medicineName,
                    );

                    if (context.mounted) {
                      Navigator.pop(context);
                    }
                  },

                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.black,
                    minimumSize:
                        const Size(double.infinity, 70),
                  ),

                  child: const Text(
                    "TAKE MEDICINE",
                    style: TextStyle(
                      fontSize: 22,
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
