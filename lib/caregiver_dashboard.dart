import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'profile_screen.dart';
import 'auth_screen.dart';
import 'notification_service.dart';
import 'performance_screen.dart';

class CaregiverDashboard extends StatefulWidget {
  const CaregiverDashboard({super.key});

  @override
  State<CaregiverDashboard> createState() => _CaregiverDashboardState();
}

class _CaregiverDashboardState extends State<CaregiverDashboard> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Timer? _alertTimer;
  final Set<String> _alertedMedicineIds = {};

  String? linkedPatientId;
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    loadLinkedPatient();

    _alertTimer = Timer.periodic(const Duration(seconds: 15), (timer) {
      if (mounted && linkedPatientId != null) {
        checkMissedMedicineNotifications();
      }
    });
  }

  @override
  void dispose() {
    _alertTimer?.cancel();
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

  Future<void> loadLinkedPatient() async {
    try {
      final currentUser = _auth.currentUser;

      if (currentUser == null) {
        setState(() {
          isLoading = false;
        });
        return;
      }

      final caregiverDoc =
          await _firestore.collection('users').doc(currentUser.uid).get();

      if (!caregiverDoc.exists) {
        setState(() {
          isLoading = false;
        });
        return;
      }

      final caregiverData = caregiverDoc.data()!;
      final caregiverPhone = (caregiverData['phone'] ?? '').toString();

      if (caregiverPhone.isEmpty) {
        setState(() {
          isLoading = false;
        });
        return;
      }

      final patientQuery = await _firestore
          .collection('users')
          .where('role', whereIn: ['Patient', 'Elder'])
          .where('caregiverPhone', isEqualTo: caregiverPhone)
          .limit(1)
          .get();

      if (patientQuery.docs.isNotEmpty) {
        linkedPatientId = patientQuery.docs.first.id;
      }

      if (linkedPatientId != null) {
        await checkMissedMedicineNotifications();
      }

      setState(() {
        isLoading = false;
      });
    } catch (e) {
      debugPrint("Caregiver loadLinkedPatient error: $e");
      setState(() {
        isLoading = false;
      });
    }
  }

  Future<void> checkMissedMedicineNotifications() async {
    if (linkedPatientId == null) return;

    final snapshot = await _firestore
        .collection('medicines')
        .where('patientId', isEqualTo: linkedPatientId)
        .get();

    for (final doc in snapshot.docs) {
      final data = doc.data();
      final reminderCount = data["reminderShownCount"] ?? 0;
      final medicineName = data["name"] ?? "Medicine";

      if (reminderCount >= 2 && !_alertedMedicineIds.contains(doc.id)) {
        _alertedMedicineIds.add(doc.id);

        await NotificationService.showNotification(
          "Missed Medicine Alert ⚠",
          "$medicineName has been missed twice",
        );
      }
    }
  }

  Future<void> openMedicineDialog() async {
    if (linkedPatientId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("No linked patient found")),
      );
      return;
    }

    final TextEditingController nameController = TextEditingController();

    String repeatType = 'daily';
    List<int> selectedWeekdays = [];
    int weekInterval = 1;
    int monthInterval = 1;

    String? medicineName = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Add Medicine"),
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

    TimeOfDay? pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.now(),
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
                            child: Text("1 week"),
                          ),
                          DropdownMenuItem(
                            value: 2,
                            child: Text("2 weeks"),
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
      final docRef = await _firestore.collection('medicines').add({
        'patientId': linkedPatientId,
        'caregiverId': _auth.currentUser?.uid ?? '',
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
        'caregiverNotified': false,
        'reminderShownCount': 0,
        'lastReminderPopupTime': null,
      });

      await NotificationService.scheduleAlarmManagerReminder(
        "Medicine Reminder",
        "Time to take $medicineName",
        pickedTime.hour,
        pickedTime.minute,
        medicineDocId: docRef.id,
        medicineName: medicineName,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Medicine added successfully ✅")),
      );
    } catch (e) {
      debugPrint("Caregiver add medicine error: $e");
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Failed to add medicine")),
      );
    }
  }

  Color getStatusColor(Map<String, dynamic> med) {
    if (med["taken"] == true) return Colors.green;

    final int nowMinutes =
        TimeOfDay.now().hour * 60 + TimeOfDay.now().minute;
    final int medMinutes = convertToMinutes(med["displayTime"] ?? "");

    if (nowMinutes > medMinutes) return Colors.red;
    return Colors.orange;
  }

  String getStatusText(Map<String, dynamic> med) {
    if (med["taken"] == true) return "Taken";

    final int nowMinutes =
        TimeOfDay.now().hour * 60 + TimeOfDay.now().minute;
    final int medMinutes = convertToMinutes(med["displayTime"] ?? "");

    if (nowMinutes > medMinutes) return "Missed";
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
    Query<Map<String, dynamic>>? medicineQuery;

    if (linkedPatientId != null) {
      medicineQuery = _firestore
          .collection('medicines')
          .where('patientId', isEqualTo: linkedPatientId);
    }

    return Scaffold(
      appBar: AppBar(
        title: const Text("Caregiver Dashboard"),
        centerTitle: true,
        actions: [
          PopupMenuButton<String>(
            onSelected: (value) async {
              if (value == 'profile') {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const ProfileScreen()),
                );
              } else if (value == 'add_medicine') {
                await openMedicineDialog();
              } else if (value == 'performance') {
                if (linkedPatientId != null) {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          PerformanceScreen(patientId: linkedPatientId!),
                    ),
                  );
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text("No linked patient found")),
                  );
                }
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
                value: 'add_medicine',
                child: Row(
                  children: [
                    Icon(Icons.add_circle_outline, color: Colors.blue),
                    SizedBox(width: 10),
                    Text("Add Medicine"),
                  ],
                ),
              ),
              PopupMenuItem(
                value: 'performance',
                child: Row(
                  children: [
                    Icon(Icons.analytics_outlined, color: Colors.deepPurple),
                    SizedBox(width: 10),
                    Text("Performance"),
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
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : linkedPatientId == null
              ? const Center(child: Text("No linked patient found"))
              : StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: medicineQuery!.snapshots(),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(child: CircularProgressIndicator());
                    }

                    if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                      return const Center(
                        child: Text("No medicine data available"),
                      );
                    }

                    final docs = snapshot.data!.docs.toList();

                    docs.sort((a, b) {
                      final aData = a.data();
                      final bData = b.data();
                      return convertToMinutes(aData["displayTime"] ?? "")
                          .compareTo(
                        convertToMinutes(bData["displayTime"] ?? ""),
                      );
                    });

                    return ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: docs.length,
                      itemBuilder: (context, index) {
                        final doc = docs[index];
                        final med = doc.data();
                        final statusColor = getStatusColor(med);
                        final statusText = getStatusText(med);
                        final missedCount = med["missedCount"] ?? 0;

                        return Card(
                          elevation: 4,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(18),
                          ),
                          margin: const EdgeInsets.symmetric(vertical: 8),
                          child: Padding(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading: const Icon(
                                    Icons.monitor_heart,
                                    color: Colors.purple,
                                  ),
                                  title: Text(
                                    med["name"] ?? '',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 20,
                                    ),
                                  ),
                                  subtitle: Text(
                                    "Time: ${med["displayTime"] ?? ''}\n"
                                    "Repeat: ${getRepeatText(med)}\n"
                                    "Status: $statusText\n"
                                    "Stock: ${med["stock"] ?? 0}\n"
                                    "Reminder count: ${med["reminderShownCount"] ?? 0}\n"
                                    "Missed Count: $missedCount",
                                    style: TextStyle(
                                      color: statusColor,
                                      fontSize: 16,
                                    ),
                                  ),
                                  trailing: statusText == "Missed"
                                      ? const Icon(
                                          Icons.warning_amber_rounded,
                                          color: Colors.red,
                                          size: 30,
                                        )
                                      : null,
                                ),
                                if (missedCount >= 2)
                                  Container(
                                    width: double.infinity,
                                    margin: const EdgeInsets.only(top: 8),
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: Colors.red.shade50,
                                      borderRadius: BorderRadius.circular(12),
                                      border: Border.all(color: Colors.red),
                                    ),
                                    child: const Text(
                                      "⚠ Alert: Patient missed this medicine 2 or more times",
                                      style: TextStyle(
                                        color: Colors.red,
                                        fontWeight: FontWeight.bold,
                                      ),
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
    );
  }
}