import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'elder_dashboard.dart';
import 'caregiver_dashboard.dart';

class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool isLogin = true;
  bool obscurePassword = true;

  final TextEditingController nameController = TextEditingController();
  final TextEditingController phoneController = TextEditingController();
  final TextEditingController caregiverPhoneController = TextEditingController();
  final TextEditingController emailController = TextEditingController();
  final TextEditingController passwordController = TextEditingController();

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  String selectedRole = 'Elder';

  // PASSWORD STRENGTH
  String getPasswordStrength(String password) {
    if (password.isEmpty) return "";
    if (password.length < 6) return "Weak";
    if (password.length < 10) return "Medium";
    return "Strong";
  }

  Color getPasswordStrengthColor(String strength) {
    if (strength == "Weak") return Colors.red;
    if (strength == "Medium") return Colors.orange;
    if (strength == "Strong") return Colors.green;
    return Colors.transparent;
  }

  // FORGOT PASSWORD
  Future<void> resetPassword() async {
    if (emailController.text.trim().isEmpty) {
      _showSnack("Please enter your email first");
      return;
    }

    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(
        email: emailController.text.trim(),
      );
      _showSnack("Password reset link sent to your email ✅");
    } catch (e) {
      _showSnack("Error: $e");
    }
  }

  Future<void> register() async {
    final name = nameController.text.trim();
    final phone = phoneController.text.trim();
    final caregiverPhone = caregiverPhoneController.text.trim();
    final email = emailController.text.trim();
    final password = passwordController.text.trim();

    if (name.isEmpty || phone.isEmpty || email.isEmpty || password.isEmpty) {
      _showSnack('Fill all required fields');
      return;
    }

    if (selectedRole == 'Elder' && caregiverPhone.isEmpty) {
      _showSnack('Enter caregiver phone number');
      return;
    }

    try {
      UserCredential userCredential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      String uid = userCredential.user!.uid;

      await _firestore.collection('users').doc(uid).set({
        'name': name,
        'email': email,
        'phone': phone,
        'role': selectedRole,
        'caregiverPhone': selectedRole == 'Elder' ? caregiverPhone : '',
        'createdAt': FieldValue.serverTimestamp(),
      });

      _showSnack('Registration successful ✅');

      setState(() {
        isLogin = true;
        passwordController.clear();
      });
    } catch (e) {
      _showSnack('Registration failed: $e');
    }
  }

  Future<void> login() async {
    final email = emailController.text.trim();
    final password = passwordController.text.trim();

    if (email.isEmpty || password.isEmpty) {
      _showSnack('Enter email and password');
      return;
    }

    try {
      UserCredential userCredential = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );

      String uid = userCredential.user!.uid;

      DocumentSnapshot userDoc =
          await _firestore.collection('users').doc(uid).get();

      final userData = userDoc.data() as Map<String, dynamic>;
      final role = userData['role'];

      if (!mounted) return;

      if (role == 'Elder') {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const ElderDashboard()),
        );
      } else {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => const CaregiverDashboard()),
        );
      }
    } catch (e) {
      _showSnack('Login failed: $e');
    }
  }

  void _showSnack(String text) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text)),
    );
  }

  InputDecoration inputDecoration(String label, IconData icon) {
    return InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon),
      filled: true,
      fillColor: Colors.white,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
      ),
    );
  }

  @override
  void dispose() {
    nameController.dispose();
    phoneController.dispose();
    caregiverPhoneController.dispose();
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final strength = getPasswordStrength(passwordController.text);

    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              // ✅ MOVED LOGO COLUMN INSIDE THE WIDGET TREE
              Container(
                width: 90,
                height: 90,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF2457F5), Color(0xFF6A4FA3)],
                  ),
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: const [
                    BoxShadow(
                      color: Colors.black26,
                      blurRadius: 10,
                      offset: Offset(0, 6),
                    )
                  ],
                ),
                child: const Icon(
                  Icons.medication_rounded,
                  size: 45,
                  color: Colors.white,
                ),
              ),

              const SizedBox(height: 16),

              const Text(
                'MediAssist',
                style: TextStyle(
                  fontSize: 36,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1,
                ),
              ),

              const SizedBox(height: 6),

              const Text(
                "Smart Medicine Reminder",
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.black54,
                ),
              ),

              const SizedBox(height: 30),

              // ✅ REGISTRATION SPECIFIC FIELDS
              if (!isLogin) ...[
                TextField(
                  controller: nameController,
                  decoration: inputDecoration('Name', Icons.person),
                ),
                const SizedBox(height: 10),
                
                TextField(
                  controller: phoneController,
                  decoration: inputDecoration('Phone', Icons.phone),
                ),
                const SizedBox(height: 10),

                // ✅ ADDED: Role Selection Dropdown
                DropdownButtonFormField<String>(
                  value: selectedRole,
                  decoration: inputDecoration('Role', Icons.group),
                  items: ['Elder', 'Caregiver'].map((String role) {
                    return DropdownMenuItem<String>(
                      value: role,
                      child: Text(role),
                    );
                  }).toList(),
                  onChanged: (String? newValue) {
                    setState(() {
                      selectedRole = newValue!;
                    });
                  },
                ),
                const SizedBox(height: 10),

                // ✅ ADDED: Caregiver Phone Field (Visible only if Elder)
                if (selectedRole == 'Elder') ...[
                  TextField(
                    controller: caregiverPhoneController,
                    decoration: inputDecoration('Caregiver Phone', Icons.contact_phone),
                  ),
                  const SizedBox(height: 10),
                ],
              ],

              // ✅ COMMON FIELDS (EMAIL & PASSWORD)
              TextField(
                controller: emailController,
                decoration: inputDecoration('Email', Icons.email),
              ),
              const SizedBox(height: 10),

              TextField(
                controller: passwordController,
                obscureText: obscurePassword,
                onChanged: (_) => setState(() {}),
                decoration: inputDecoration('Password', Icons.lock).copyWith(
                  suffixIcon: IconButton(
                    icon: Icon(
                      obscurePassword
                          ? Icons.visibility_off
                          : Icons.visibility,
                    ),
                    onPressed: () {
                      setState(() {
                        obscurePassword = !obscurePassword;
                      });
                    },
                  ),
                ),
              ),

              // ✅ PASSWORD STRENGTH (REGISTER ONLY)
              if (!isLogin && passwordController.text.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      "Password strength: $strength",
                      style: TextStyle(
                        color: getPasswordStrengthColor(strength),
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),

              // ✅ FORGOT PASSWORD (LOGIN ONLY)
              if (isLogin)
                Align(
                  alignment: Alignment.centerRight,
                  child: TextButton(
                    onPressed: resetPassword,
                    child: const Text("Forgot Password?"),
                  ),
                ),

              const SizedBox(height: 20),

              ElevatedButton(
                onPressed: isLogin ? login : register,
                child: Text(isLogin ? "Login" : "Register"),
              ),

              TextButton(
                onPressed: () {
                  setState(() {
                    isLogin = !isLogin;
                  });
                },
                child: Text(isLogin
                    ? "Don't have an account? Register"
                    : "Already have an account? Login"),
              )
            ],
          ),
        ),
      ),
    );
  }
}