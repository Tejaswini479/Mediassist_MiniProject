import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Map<String, dynamic>? userData;
  int medicineCount = 0;
  bool isLoading = true;

  @override
  void initState() {
    super.initState();
    loadProfile();
  }

  Future<void> loadProfile() async {
    try {
      final currentUser = _auth.currentUser;

      if (currentUser == null) {
        setState(() {
          isLoading = false;
        });
        return;
      }

      final userDoc =
          await _firestore.collection('users').doc(currentUser.uid).get();

      if (!userDoc.exists) {
        setState(() {
          isLoading = false;
        });
        return;
      }

      userData = userDoc.data();

      final String role = (userData?['role'] ?? '').toString();

      if (role == 'Patient' || role == 'Elder') {
        final medQuery = await _firestore
            .collection('medicines')
            .where('patientId', isEqualTo: currentUser.uid)
            .get();

        medicineCount = medQuery.docs.length;
      } else {
        final caregiverPhone = (userData?['phone'] ?? '').toString();

        if (caregiverPhone.isNotEmpty) {
          final patientQuery = await _firestore
              .collection('users')
              .where('role', whereIn: ['Patient', 'Elder'])
              .where('caregiverPhone', isEqualTo: caregiverPhone)
              .limit(1)
              .get();

          if (patientQuery.docs.isNotEmpty) {
            final linkedPatientId = patientQuery.docs.first.id;

            final medQuery = await _firestore
                .collection('medicines')
                .where('patientId', isEqualTo: linkedPatientId)
                .get();

            medicineCount = medQuery.docs.length;
          } else {
            medicineCount = 0;
          }
        } else {
          medicineCount = 0;
        }
      }

      setState(() {
        isLoading = false;
      });
    } catch (e) {
      debugPrint("Profile load error: $e");
      setState(() {
        isLoading = false;
      });
    }
  }

  Future<void> openEditDialog() async {
    if (userData == null) return;

    final nameCtrl = TextEditingController(text: userData!['name'] ?? '');
    final phoneCtrl = TextEditingController(text: userData!['phone'] ?? '');
    final caregiverCtrl =
        TextEditingController(text: userData!['caregiverPhone'] ?? '');

    final String role = (userData!['role'] ?? '').toString();
    final bool isPatient = role == 'Patient' || role == 'Elder';

    await showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Edit Profile'),
        content: SingleChildScrollView(
          child: Column(
            children: [
              TextField(
                controller: nameCtrl,
                decoration: const InputDecoration(labelText: 'Name'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: phoneCtrl,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Phone'),
              ),
              const SizedBox(height: 10),
              if (isPatient)
                TextField(
                  controller: caregiverCtrl,
                  keyboardType: TextInputType.phone,
                  decoration:
                      const InputDecoration(labelText: 'Caregiver Phone'),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () async {
              final currentUser = _auth.currentUser;
              if (currentUser == null) return;

              final updates = <String, dynamic>{
                'name': nameCtrl.text.trim(),
                'phone': phoneCtrl.text.trim(),
              };

              if (isPatient) {
                updates['caregiverPhone'] = caregiverCtrl.text.trim();
              }

              await _firestore
                  .collection('users')
                  .doc(currentUser.uid)
                  .update(updates);

              if (!mounted) return;
              Navigator.pop(context);

              setState(() {
                isLoading = true;
              });

              await loadProfile();
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Widget infoTile(IconData icon, String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 18, color: Colors.black54),
            const SizedBox(width: 8),
            Text(
              label,
              style: const TextStyle(
                fontWeight: FontWeight.w500,
                color: Colors.black87,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            color: const Color(0xFFF7F8FC),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            value.isEmpty ? '-' : value,
            style: const TextStyle(fontSize: 16),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (isLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (userData == null) {
      return const Scaffold(
        body: Center(child: Text('Profile not found')),
      );
    }

    final String role = (userData!['role'] ?? '').toString();
    final bool isPatient = role == 'Patient' || role == 'Elder';
    final String displayRole = isPatient ? 'Patient' : 'Caregiver';

    return Scaffold(
      appBar: AppBar(title: const Text('My Profile')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'My Profile',
              style: TextStyle(fontSize: 34, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            const Text(
              'Manage your account information',
              style: TextStyle(color: Colors.black54, fontSize: 16),
            ),
            const SizedBox(height: 18),

            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: const Color(0xFFDEE3F0)),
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
                children: [
                  CircleAvatar(
                    radius: 42,
                    backgroundColor: const Color(0xFF2457F5),
                    child: const Icon(
                      Icons.person,
                      color: Colors.white,
                      size: 42,
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    userData!['name'] ?? '',
                    style: const TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    displayRole,
                    style: const TextStyle(
                      color: Colors.black54,
                      fontSize: 17,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF2F5FF),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Column(
                      children: [
                        Text(
                          isPatient
                              ? 'Medicines Count'
                              : 'Linked Patient Medicines',
                          style: const TextStyle(
                            color: Color(0xFF2457F5),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '$medicineCount',
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF2457F5),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: openEditDialog,
                      icon: const Icon(Icons.edit_outlined),
                      label: const Text('Edit Profile'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2457F5),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 18),

            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border.all(color: const Color(0xFFDEE3F0)),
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
                    'Profile Information',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 18),
                  infoTile(
                    Icons.person_outline,
                    'Full Name',
                    userData!['name'] ?? '',
                  ),
                  const SizedBox(height: 16),
                  infoTile(
                    Icons.email_outlined,
                    'Email Address',
                    userData!['email'] ?? '',
                  ),
                  const SizedBox(height: 16),
                  infoTile(
                    Icons.phone_outlined,
                    'Phone Number',
                    userData!['phone'] ?? '',
                  ),
                  const SizedBox(height: 16),
                  if (isPatient) ...[
                    infoTile(
                      Icons.contact_phone_outlined,
                      'Caregiver Phone',
                      userData!['caregiverPhone'] ?? '',
                    ),
                    const SizedBox(height: 16),
                  ],
                  infoTile(
                    Icons.badge_outlined,
                    'Role',
                    displayRole,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}