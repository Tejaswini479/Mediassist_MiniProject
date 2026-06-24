import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class PerformanceScreen extends StatefulWidget {
  final String patientId;

  const PerformanceScreen({
    super.key,
    required this.patientId,
  });

  @override
  State<PerformanceScreen> createState() => _PerformanceScreenState();
}

class _PerformanceScreenState extends State<PerformanceScreen> {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  bool isLoading = true;

  int totalMedicines = 0;
  int takenMedicines = 0;
  int missedMedicines = 0;
  int highMissMedicines = 0;
  int lowStockMedicines = 0;

  double adherencePercent = 0;

  @override
  void initState() {
    super.initState();
    loadPerformance();
  }

  Future<void> loadPerformance() async {
    try {
      final snapshot = await _firestore
          .collection('medicines')
          .where('patientId', isEqualTo: widget.patientId)
          .get();

      final docs = snapshot.docs;

      totalMedicines = docs.length;
      takenMedicines = 0;
      missedMedicines = 0;
      highMissMedicines = 0;
      lowStockMedicines = 0;

      for (final doc in docs) {
        final data = doc.data();

        final bool taken = data['taken'] ?? false;
        final int missedCount = data['missedCount'] ?? 0;
        final int stock = data['stock'] ?? 0;
        final int stockThreshold = data['stockThreshold'] ?? 2;

        if (taken) {
          takenMedicines++;
        } else {
          missedMedicines++;
        }

        if (missedCount >= 2) {
          highMissMedicines++;
        }

        if (stock <= stockThreshold) {
          lowStockMedicines++;
        }
      }

      if (totalMedicines > 0) {
        adherencePercent = (takenMedicines / totalMedicines) * 100;
      } else {
        adherencePercent = 0;
      }

      setState(() {
        isLoading = false;
      });
    } catch (e) {
      debugPrint("Performance load error: $e");
      setState(() {
        isLoading = false;
      });
    }
  }

  Widget statCard(String title, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [
          BoxShadow(
            blurRadius: 10,
            color: Colors.black12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 24,
            backgroundColor: color.withOpacity(0.12),
            child: Icon(icon, color: color),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15,
                    color: Colors.black54,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  value,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget progressCard() {
    final color = adherencePercent >= 80
        ? Colors.green
        : adherencePercent >= 50
            ? Colors.orange
            : Colors.red;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [
          BoxShadow(
            blurRadius: 10,
            color: Colors.black12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Adherence Performance",
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            "${adherencePercent.toStringAsFixed(1)}%",
            style: TextStyle(
              fontSize: 28,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: adherencePercent / 100,
              minHeight: 12,
              backgroundColor: Colors.grey.shade300,
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            adherencePercent >= 80
                ? "Good adherence"
                : adherencePercent >= 50
                    ? "Average adherence"
                    : "Needs improvement",
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget summaryCard() {
    String message;

    if (adherencePercent >= 80) {
      message = "Patient is maintaining medicines well.";
    } else if (adherencePercent >= 50) {
      message = "Patient is taking some medicines but missing a few.";
    } else {
      message = "Patient needs close caregiver attention.";
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [
          BoxShadow(
            blurRadius: 10,
            color: Colors.black12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.insights, color: Colors.deepPurple, size: 28),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                fontSize: 16,
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Performance"),
        centerTitle: true,
      ),
      body: isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: loadPerformance,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  progressCard(),
                  const SizedBox(height: 16),
                  statCard(
                    "Total Medicines",
                    totalMedicines.toString(),
                    Icons.medication_outlined,
                    Colors.blue,
                  ),
                  const SizedBox(height: 12),
                  statCard(
                    "Taken Medicines",
                    takenMedicines.toString(),
                    Icons.check_circle_outline,
                    Colors.green,
                  ),
                  const SizedBox(height: 12),
                  statCard(
                    "Missed Medicines",
                    missedMedicines.toString(),
                    Icons.warning_amber_rounded,
                    Colors.red,
                  ),
                  const SizedBox(height: 12),
                  statCard(
                    "Missed 2+ Times",
                    highMissMedicines.toString(),
                    Icons.error_outline,
                    Colors.deepOrange,
                  ),
                  const SizedBox(height: 12),
                  statCard(
                    "Low Stock Medicines",
                    lowStockMedicines.toString(),
                    Icons.inventory_2_outlined,
                    Colors.purple,
                  ),
                  const SizedBox(height: 16),
                  summaryCard(),
                ],
              ),
            ),
    );
  }
}