import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'notification_service.dart';
import 'profile_screen.dart';
import 'auth_screen.dart';
import 'reminder_screen.dart';

class ElderDashboard extends StatefulWidget {
  const ElderDashboard({super.key});

  @override
  State<ElderDashboard> createState() => _ElderDashboardState();
}

class _ElderDashboardState extends State<ElderDashboard> {
  Timer? _refreshTimer;

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  String get currentUid => _auth.currentUser!.uid;

  @override
  void initState() {
    super.initState();

resetMedicinesForNewDay();

    _refreshTimer = Timer.periodic(const Duration(seconds: 10), (timer) {
      if (mounted) {
        resetMedicinesForNewDay();
        setState(() {});
        _checkAndOpenReminder();
      }
    });
  }

  @override
  void dispose() {
    _refreshTimer?.cancel();
    super.dispose();
  }

  int convertToMinutes(String time) {
    if (time.trim().isEmpty) return 0;

    final parts = time.trim().split(" ");
    final timePart = parts[0];
    final timeParts = timePart.split(":");

    if (timeParts.length < 2) return 0;

    int hour = int.tryParse(timeParts[0]) ?? 0;
    int minute = int.tryParse(timeParts[1]) ?? 0;

    if (parts.length > 1) {
      final period = parts[1].toUpperCase();
      if (period == "PM" && hour != 12) hour += 12;
      if (period == "AM" && hour == 12) hour = 0;
    }

    return hour * 60 + minute;
  }

  String getRepeatText(Map<String, dynamic> med) {
    final repeatType = med['repeatType'] ?? 'daily';

    if (repeatType == 'daily') {
      return 'Daily';
    } else if (repeatType == 'weekdays') {
      final List<dynamic> days = med['weekdays'] ?? [];
      const names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

      final text = days
          .map((e) {
            final index = (e as int) - 1;
            if (index >= 0 && index < names.length) {
              return names[index];
            }
            return '';
          })
          .where((e) => e.isNotEmpty)
          .join(', ');

      return text.isEmpty ? 'Specific weekdays' : 'Weekdays: $text';
    } else if (repeatType == 'weekly_interval') {
      return 'Every ${med['weekInterval'] ?? 1} week(s)';
    } else if (repeatType == 'monthly_interval') {
      return 'Every ${med['monthInterval'] ?? 1} month(s)';
    }

    return 'Daily';
  }

  Future<void> _checkAndOpenReminder() async {
    final snapshot = await _firestore
        .collection('medicines')
        .where('patientId', isEqualTo: currentUid)
        .where('taken', isEqualTo: false)
        .get();

    final now = DateTime.now();
    final nowMinutes = now.hour * 60 + now.minute;

    for (final doc in snapshot.docs) {
      final med = doc.data();

      final medMinutes = convertToMinutes(med["displayTime"] ?? "");
      final int reminderCount = med['reminderShownCount'] ?? 0;
      final lastPopup = med['lastReminderPopupTime'];

      bool shouldShow = false;

      if (nowMinutes >= medMinutes && reminderCount == 0) {
        shouldShow = true;
      }

      if (lastPopup != null && reminderCount < 2) {
        final lastTime = (lastPopup as Timestamp).toDate();
        final diff = now.difference(lastTime).inMinutes;

        if (diff >= 2) {
          shouldShow = true;
        }
      }

      if (shouldShow) {
        final int newReminderCount = reminderCount + 1;

        await _firestore.collection('medicines').doc(doc.id).update({
          'reminderShownCount': newReminderCount,
          'lastReminderPopupTime': FieldValue.serverTimestamp(),
        });

        if (!mounted) return;

        await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => ReminderScreen(
              medicineId: doc.id,
              medicineName: med["name"] ?? "Medicine",
              medicineTime: med["displayTime"] ?? "",
            ),
          ),
        );

        if (newReminderCount >= 2 && !(med['caregiverNotified'] ?? false)) {
          await _firestore.collection('medicines').doc(doc.id).update({
            'missedCount': (med["missedCount"] ?? 0) + 1,
            'caregiverNotified': true,
            'lastReminderDate': DateTime.now().toString().substring(0, 10),
          });

          await NotificationService.showNotification(
            "Missed Medicine ⚠",
            "${med["name"]} was missed twice",
          );
        }

        break;
      }
    }

    debugPrint("Checked reminders at ${DateTime.now()}");
  }



Future<void> resetMedicinesForNewDay() async {
  final today = DateTime.now().toString().substring(0, 10);

  final snapshot = await _firestore
      .collection('medicines')
      .where('patientId', isEqualTo: currentUid)
      .where('taken', isEqualTo: true)
      .get();

  for (final doc in snapshot.docs) {
    final med = doc.data();
    final lastTakenDate = med['lastTakenDate'] ?? '';

    if (lastTakenDate.isNotEmpty && lastTakenDate != today) {
      await _firestore.collection('medicines').doc(doc.id).update({
        'taken': false,
        'reminderShownCount': 0,
        'lastReminderPopupTime': null,
        'caregiverNotified': false,
      });
    }
  }
}
  Future<void> openMedicineDialog({
    String? docId,
    String? oldName,
    String? oldDisplayTime,
    bool? oldTaken,
    int? oldStock,
    int? oldStockThreshold,
    int? oldDosagePerTake,
    String? oldCaregiverId,
    String? oldRepeatType,
    List<dynamic>? oldWeekdays,
    int? oldWeekInterval,
    int? oldMonthInterval,
  }) async {
    final TextEditingController nameController =
        TextEditingController(text: oldName ?? "");

    String repeatType = oldRepeatType ?? 'daily';
    List<int> selectedWeekdays =
        (oldWeekdays ?? []).map((e) => e as int).toList();
    int weekInterval = oldWeekInterval ?? 1;
    int monthInterval = oldMonthInterval ?? 1;

    String? medicineName = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(docId == null ? "Add Medicine" : "Edit Medicine"),
        content: TextField(
          controller: nameController,
          decoration: const InputDecoration(
            hintText: "e.g. Paracetamol",
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context, nameController.text.trim());
            },
            child: const Text("Next"),
          ),
        ],
      ),
    );

    if (medicineName == null || medicineName.isEmpty) return;

    TimeOfDay initialTime = TimeOfDay.now();

    if (oldDisplayTime != null && oldDisplayTime.isNotEmpty) {
      final parts = oldDisplayTime.trim().split(" ");
      final hm = parts[0].split(":");

      if (hm.length >= 2) {
        int hour = int.tryParse(hm[0]) ?? 0;
        int minute = int.tryParse(hm[1]) ?? 0;

        if (parts.length > 1) {
          final period = parts[1].toUpperCase();
          if (period == "PM" && hour != 12) hour += 12;
          if (period == "AM" && hour == 12) hour = 0;
        }

        initialTime = TimeOfDay(hour: hour, minute: minute);
      }
    }

    TimeOfDay? pickedTime = await showTimePicker(
      context: context,
      initialTime: initialTime,
    );

    if (pickedTime == null) return;

    final List<String> weekdayNames = [
      'Mon',
      'Tue',
      'Wed',
      'Thu',
      'Fri',
      'Sat',
      'Sun',
    ];

    await showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text("Repeat Schedule"),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    RadioListTile<String>(
                      title: const Text("Daily"),
                      value: 'daily',
                      groupValue: repeatType,
                      onChanged: (value) {
                        setDialogState(() {
                          repeatType = value!;
                        });
                      },
                    ),
                    RadioListTile<String>(
                      title: const Text("Specific weekdays"),
                      value: 'weekdays',
                      groupValue: repeatType,
                      onChanged: (value) {
                        setDialogState(() {
                          repeatType = value!;
                        });
                      },
                    ),
                    if (repeatType == 'weekdays')
                      Wrap(
                        spacing: 8,
                        children: List.generate(7, (index) {
                          final dayNumber = index + 1;
                          final isSelected =
                              selectedWeekdays.contains(dayNumber);

                          return FilterChip(
                            label: Text(weekdayNames[index]),
                            selected: isSelected,
                            onSelected: (selected) {
                              setDialogState(() {
                                if (selected) {
                                  if (!selectedWeekdays.contains(dayNumber)) {
                                    selectedWeekdays.add(dayNumber);
                                  }
                                } else {
                                  selectedWeekdays.remove(dayNumber);
                                }
                              });
                            },
                          );
                        }),
                      ),
                    const SizedBox(height: 10),
                    RadioListTile<String>(
                      title: const Text("Every N weeks"),
                      value: 'weekly_interval',
                      groupValue: repeatType,
                      onChanged: (value) {
                        setDialogState(() {
                          repeatType = value!;
                        });
                      },
                    ),
                    if (repeatType == 'weekly_interval')
                      DropdownButtonFormField<int>(
                        value: weekInterval,
                        decoration: const InputDecoration(
                          labelText: "Week interval",
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 1,
                            child: Text("Every 1 week"),
                          ),
                          DropdownMenuItem(
                            value: 2,
                            child: Text("Every 2 weeks"),
                          ),
                        ],
                        onChanged: (value) {
                          setDialogState(() {
                            weekInterval = value ?? 1;
                          });
                        },
                      ),
                    const SizedBox(height: 10),
                    RadioListTile<String>(
                      title: const Text("Every N months"),
                      value: 'monthly_interval',
                      groupValue: repeatType,
                      onChanged: (value) {
                        setDialogState(() {
                          repeatType = value!;
                        });
                      },
                    ),
                    if (repeatType == 'monthly_interval')
                      DropdownButtonFormField<int>(
                        value: monthInterval,
                        decoration: const InputDecoration(
                          labelText: "Month interval",
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 1,
                            child: Text("Every 1 month"),
                          ),
                          DropdownMenuItem(
                            value: 2,
                            child: Text("Every 2 months"),
                          ),
                          DropdownMenuItem(
                            value: 3,
                            child: Text("Every 3 months"),
                          ),
                          DropdownMenuItem(
                            value: 6,
                            child: Text("Every 6 months"),
                          ),
                        ],
                        onChanged: (value) {
                          setDialogState(() {
                            monthInterval = value ?? 1;
                          });
                        },
                      ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text("Done"),
                ),
              ],
            );
          },
        );
      },
    );

    if (repeatType == 'weekdays' && selectedWeekdays.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Please select at least one weekday")),
      );
      return;
    }

    final String formattedTime = pickedTime.format(context);

    try {
      if (docId == null) {
        final docRef = await _firestore.collection('medicines').add({
          'patientId': currentUid,
          'caregiverId': '',
          'name': medicineName,
          'hour': pickedTime.hour,
          'minute': pickedTime.minute,
          'displayTime': formattedTime,
          'taken': false,
          'missedCount': 0,
          'stock': 10,
          'stockThreshold': 2,
          'dosagePerTake': 1,
          'lastTakenAt': null,
          'lastReminderDate': '',
          'createdAt': FieldValue.serverTimestamp(),
          'repeatType': repeatType,
          'weekdays': selectedWeekdays,
          'weekInterval': weekInterval,
          'monthInterval': monthInterval,
          'reminderShownCount': 0,
          'lastReminderPopupTime': null,
          'caregiverNotified': false,
          'lastTakenDate': '',
        });

        await NotificationService.scheduleAlarmManagerReminder(
          "Medicine Reminder",
          "Time to take $medicineName",
          pickedTime.hour,
          pickedTime.minute,
          medicineDocId: docRef.id,
          medicineName: medicineName,
        );
      } else {
        await _firestore.collection('medicines').doc(docId).update({
          'name': medicineName,
          'hour': pickedTime.hour,
          'minute': pickedTime.minute,
          'displayTime': formattedTime,
          'taken': oldTaken ?? false,
          'stock': oldStock ?? 10,
          'stockThreshold': oldStockThreshold ?? 2,
          'dosagePerTake': oldDosagePerTake ?? 1,
          'caregiverId': oldCaregiverId ?? '',
          'repeatType': repeatType,
          'weekdays': selectedWeekdays,
          'weekInterval': weekInterval,
          'monthInterval': monthInterval,
          'reminderShownCount': 0,
          'lastReminderPopupTime': null,
          'caregiverNotified': false,
          'lastTakenDate': '',
        });

        await NotificationService.scheduleAlarmManagerReminder(
          "Medicine Reminder",
          "Time to take $medicineName",
          pickedTime.hour,
          pickedTime.minute,
          medicineDocId: docId,
          medicineName: medicineName,
        );
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            docId == null
                ? "Medicine added successfully ✅"
                : "Medicine updated successfully ✅",
          ),
        ),
      );
    } catch (e) {
      debugPrint("Medicine save/schedule error: $e");
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Failed to save medicine")),
      );
    }
  }

  Future<void> deleteMedicine(String docId) async {
    await _firestore.collection('medicines').doc(docId).delete();
  }

  Color getStatusColor(Map<String, dynamic> med) {
    if (med["taken"] == true) return Colors.green;

    final int nowMinutes =
        TimeOfDay.now().hour * 60 + TimeOfDay.now().minute;
    final int medMinutes = convertToMinutes(med["displayTime"] ?? "");

    if (nowMinutes > medMinutes) return Colors.red;
    return Colors.orange;
  }

  String getStatusText(Map<String, dynamic> med, String docId) {
    if (med["taken"] == true) return "Taken";

    final int nowMinutes =
        TimeOfDay.now().hour * 60 + TimeOfDay.now().minute;
    final int medMinutes = convertToMinutes(med["displayTime"] ?? "");

    if (nowMinutes > medMinutes) {
      return "Missed";
    }

    return "Pending";
  }

  Future<void> logout() async {
    await _auth.signOut();

    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const AuthScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final medicineStream = _firestore
        .collection('medicines')
        .where('patientId', isEqualTo: currentUid)
        .snapshots();

    return Scaffold(
      appBar: AppBar(
        title: const Text("Patient Dashboard"),
        centerTitle: true,
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) async {
              if (value == 'profile') {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ProfileScreen()),
                );
              } else if (value == 'logout') {
                await logout();
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: 'profile',
                child: Row(
                  children: [
                    Icon(Icons.person_outline),
                    SizedBox(width: 10),
                    Text("Profile"),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'logout',
                child: Row(
                  children: [
                    Icon(Icons.logout, color: Colors.red),
                    SizedBox(width: 10),
                    Text("Logout"),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            ElevatedButton.icon(
              onPressed: () => openMedicineDialog(),
              icon: const Icon(Icons.add),
              label: const Text("Add Medicine"),
              style: ElevatedButton.styleFrom(
                minimumSize: const Size(double.infinity, 50),
                backgroundColor: const Color(0xFF2457F5),
                foregroundColor: Colors.white,
                textStyle: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Expanded(
              child: StreamBuilder<QuerySnapshot>(
                stream: medicineStream,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                    return const Center(child: Text("No medicines added 💊"));
                  }

                  final docs = snapshot.data!.docs.toList();

                  docs.sort((a, b) {
                    final aData = a.data() as Map<String, dynamic>;
                    final bData = b.data() as Map<String, dynamic>;
                    return convertToMinutes(aData["displayTime"] ?? "")
                        .compareTo(convertToMinutes(bData["displayTime"] ?? ""));
                  });

                  return ListView.builder(
                    itemCount: docs.length,
                    itemBuilder: (context, index) {
                      final doc = docs[index];
                      final med = doc.data() as Map<String, dynamic>;
                      final statusColor = getStatusColor(med);

                      return Card(
                        elevation: 4,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(18),
                        ),
                        margin: const EdgeInsets.symmetric(vertical: 6),
                        child: ListTile(
                          leading: const Icon(
                            Icons.medication,
                            color: Colors.blue,
                          ),
                          title: Text(
                            med["name"] ?? '',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                "Time: ${med["displayTime"] ?? ''}\n"
                                "Repeat: ${getRepeatText(med)}\n"
                                "Status: ${getStatusText(med, doc.id)}\n"
                                "Stock: ${med["stock"] ?? 0}",
                                style: TextStyle(color: statusColor),
                              ),
                              const SizedBox(height: 8),
                              if (med["taken"] == false)
                                ElevatedButton(
                                  onPressed: () async {
                                    await _firestore
                                        .collection('medicines')
                                        .doc(doc.id)
                                        .update({
                                      'taken': true,
                                      'lastTakenAt':
                                          FieldValue.serverTimestamp(),
                                      'lastTakenDate': DateTime.now()
                                          .toString().substring(0,10),
                                      'missedCount': 0,
                                      'reminderShownCount': 0,
                                      'lastReminderPopupTime': null,
                                      'caregiverNotified': false,
                                      'stock': (med["stock"] ?? 1) -
                                          (med["dosagePerTake"] ?? 1),
                                    });
                                  },
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.black,
                                    minimumSize: const Size(
                                      double.infinity,
                                      45,
                                    ),
                                  ),
                                  child: Text(
                                    med["taken"] == false &&
                                            getStatusText(med, doc.id) ==
                                                "Missed"
                                        ? "TAKE NOW ⚠"
                                        : "TAKE MEDICINE",
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          trailing: PopupMenuButton<String>(
                            onSelected: (value) async {
                              if (value == 'edit') {
                                await openMedicineDialog(
                                  docId: doc.id,
                                  oldName: med["name"],
                                  oldDisplayTime: med["displayTime"],
                                  oldTaken: med["taken"] ?? false,
                                  oldStock: med["stock"] ?? 10,
                                  oldStockThreshold:
                                      med["stockThreshold"] ?? 2,
                                  oldDosagePerTake:
                                      med["dosagePerTake"] ?? 1,
                                  oldCaregiverId: med["caregiverId"] ?? '',
                                  oldRepeatType: med["repeatType"] ?? 'daily',
                                  oldWeekdays: med["weekdays"] ?? [],
                                  oldWeekInterval: med["weekInterval"] ?? 1,
                                  oldMonthInterval: med["monthInterval"] ?? 1,
                                );
                              } else if (value == 'delete') {
                                await deleteMedicine(doc.id);
                              }
                            },
                            itemBuilder: (context) => const [
                              PopupMenuItem(
                                value: 'edit',
                                child: Row(
                                  children: [
                                    Icon(Icons.edit, color: Colors.blue),
                                    SizedBox(width: 10),
                                    Text("Edit"),
                                  ],
                                ),
                              ),
                              PopupMenuItem(
                                value: 'delete',
                                child: Row(
                                  children: [
                                    Icon(Icons.delete, color: Colors.red),
                                    SizedBox(width: 10),
                                    Text("Delete"),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}