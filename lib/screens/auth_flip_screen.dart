import 'dart:math';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

enum AuthMethod { email, phone }

class AuthFlipScreen extends StatefulWidget {
  const AuthFlipScreen({super.key});

  @override
  State<AuthFlipScreen> createState() => _AuthFlipScreenState();
}

class _AuthFlipScreenState extends State<AuthFlipScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;
  bool _isFront = true;

  // Mode & Role Selection
  AuthMethod _selectedMethod = AuthMethod.phone;
  String _selectedRole = 'client'; // 'client' or 'fundi'

  // Controllers
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _phoneController = TextEditingController();
  final _otpController = TextEditingController();
  final _nameController = TextEditingController();

  // OTP & Loading State
  String? _verificationId;
  bool _otpSent = false;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();

    _emailController.clear();
    _passwordController.clear();
    _phoneController.clear();
    _otpController.clear();
    _nameController.clear();
    _isLoading = false;
    _otpSent = false;

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );

    _animation = Tween<double>(begin: 0, end: 1).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOutBack),
    );
  }

  void _flipCard() {
    FocusScope.of(context).unfocus();
    setState(() => _otpSent = false);
    if (_isFront) {
      _controller.forward();
    } else {
      _controller.reverse();
    }
    setState(() => _isFront = !_isFront);
  }

  // Guaranteed Navigation Handler
  void _finishAuth() {
    if (!mounted) return;
    setState(() => _isLoading = false);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (Navigator.canPop(context)) {
        Navigator.of(context).pop();
      } else {
        Navigator.of(context).pushReplacementNamed('/');
      }
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _phoneController.dispose();
    _otpController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  // Non-blocking Profile Writer
  Future<void> _saveUserProfile(User user, {String? phone}) async {
    try {
      final userDoc = FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid);

      final docSnapshot = await userDoc.get().timeout(
        const Duration(seconds: 3),
        onTimeout: () => throw Exception('Firestore timeout'),
      );

      if (!docSnapshot.exists) {
        final isClient = _selectedRole == 'client';
        await userDoc.set({
          'uid': user.uid,
          'name': _nameController.text.trim().isEmpty
              ? (user.displayName ?? 'New User')
              : _nameController.text.trim(),
          'email': user.email ?? _emailController.text.trim(),
          'phoneNumber':
              phone ?? user.phoneNumber ?? _phoneController.text.trim(),
          'createdAt': FieldValue.serverTimestamp(),
          'role': _selectedRole,
          'isOnboarded': isClient,
        }, SetOptions(merge: true));
      }
    } catch (e) {
      debugPrint("Firestore Profile Warning (Non-fatal): $e");
    }
  }

  // EMAIL LOGIN
  Future<void> _loginWithEmail() async {
    if (_emailController.text.trim().isEmpty ||
        _passwordController.text.trim().isEmpty) {
      _showSnackBar("Fill in both email and password");
      return;
    }

    setState(() => _isLoading = true);

    try {
      await FirebaseAuth.instance.signInWithEmailAndPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text.trim(),
      );
      _finishAuth();
    } on FirebaseAuthException catch (e) {
      _showSnackBar(e.message ?? "Login failed");
    } catch (e) {
      _showSnackBar("Error during login: $e");
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // EMAIL REGISTRATION
  Future<void> _registerWithEmail() async {
    if (_emailController.text.trim().isEmpty ||
        _passwordController.text.trim().isEmpty) {
      _showSnackBar("Fill in all details");
      return;
    }

    setState(() => _isLoading = true);

    try {
      UserCredential userCredential = await FirebaseAuth.instance
          .createUserWithEmailAndPassword(
            email: _emailController.text.trim(),
            password: _passwordController.text.trim(),
          );

      if (userCredential.user != null) {
        await _saveUserProfile(userCredential.user!);
      }

      _finishAuth();
    } on FirebaseAuthException catch (e) {
      _showSnackBar(e.message ?? "Registration failed");
    } catch (e) {
      _showSnackBar("Error: $e");
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // PHONE AUTH HANDLERS
  Future<void> _sendOtp() async {
    final rawPhone = _phoneController.text.trim();
    if (rawPhone.isEmpty) {
      _showSnackBar("Please enter your phone number.");
      return;
    }

    String formattedPhone = rawPhone;
    if (rawPhone.startsWith('0')) {
      formattedPhone = '+254${rawPhone.substring(1)}';
    } else if (!rawPhone.startsWith('+')) {
      formattedPhone = '+254$rawPhone';
    }

    setState(() => _isLoading = true);

    try {
      await FirebaseAuth.instance.verifyPhoneNumber(
        phoneNumber: formattedPhone,
        verificationCompleted: (PhoneAuthCredential credential) async {
          UserCredential userCredential = await FirebaseAuth.instance
              .signInWithCredential(credential);

          if (userCredential.user != null) {
            await _saveUserProfile(userCredential.user!, phone: formattedPhone);
          }
          _finishAuth();
        },
        verificationFailed: (FirebaseAuthException e) {
          if (mounted) setState(() => _isLoading = false);
          _showSnackBar(e.message ?? "Phone verification failed");
        },
        codeSent: (String verificationId, int? resendToken) {
          if (mounted) {
            setState(() {
              _verificationId = verificationId;
              _otpSent = true;
              _isLoading = false;
            });
          }
          _showSnackBar("OTP Code sent to $formattedPhone");
        },
        codeAutoRetrievalTimeout: (String verificationId) {
          _verificationId = verificationId;
        },
      );
    } catch (e) {
      if (mounted) setState(() => _isLoading = false);
      _showSnackBar("Unexpected error: $e");
    }
  }

  Future<void> _verifyOtpAndLogin() async {
    final smsCode = _otpController.text.trim();
    if (smsCode.isEmpty || _verificationId == null) {
      _showSnackBar("Please enter the 6-digit OTP code.");
      return;
    }

    setState(() => _isLoading = true);

    try {
      PhoneAuthCredential credential = PhoneAuthProvider.credential(
        verificationId: _verificationId!,
        smsCode: smsCode,
      );

      UserCredential userCredential = await FirebaseAuth.instance
          .signInWithCredential(credential);

      if (userCredential.user != null) {
        await _saveUserProfile(
          userCredential.user!,
          phone: _phoneController.text.trim(),
        );
      }

      _finishAuth();
    } on FirebaseAuthException catch (e) {
      _showSnackBar(e.message ?? "Invalid OTP Code");
    } catch (e) {
      _showSnackBar("Authentication failed: $e");
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _showSnackBar(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: const Color(0xFF10B981)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0E1110),
      body: SafeArea(
        child: Stack(
          children: [
            // Always-visible back button with fallback route handling
            Positioned(
              top: 12,
              left: 12,
              child: IconButton(
                icon: const Icon(
                  Icons.arrow_back_ios_new,
                  color: Colors.white,
                  size: 20,
                ),
                onPressed: () {
                  if (Navigator.canPop(context)) {
                    Navigator.of(context).pop();
                  } else {
                    // Fallback to landing page route if stack cannot be popped
                    Navigator.of(context).pushReplacementNamed('/');
                  }
                },
                tooltip: 'Back to Landing Page',
              ),
            ),
            Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24.0),
                child: AnimatedBuilder(
                  animation: _animation,
                  builder: (context, child) {
                    final angle = _animation.value * pi;
                    final isUnder = angle > pi / 2;

                    return Transform(
                      transform: Matrix4.identity()
                        ..setEntry(3, 2, 0.001)
                        ..rotateY(angle),
                      alignment: Alignment.center,
                      child: isUnder
                          ? Transform(
                              transform: Matrix4.identity()..rotateY(pi),
                              alignment: Alignment.center,
                              child: _buildRegisterCard(),
                            )
                          : _buildLoginCard(),
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMethodToggle() {
    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF0E1110),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFF252E29)),
      ),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              onTap: () => setState(() {
                _selectedMethod = AuthMethod.phone;
                _otpSent = false;
                _isLoading = false;
              }),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: _selectedMethod == AuthMethod.phone
                      ? const Color(0xFF10B981)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Center(
                  child: Text(
                    "Phone / OTP",
                    style: GoogleFonts.plusJakartaSans(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: GestureDetector(
              onTap: () => setState(() {
                _selectedMethod = AuthMethod.email;
                _isLoading = false;
              }),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  color: _selectedMethod == AuthMethod.email
                      ? const Color(0xFF10B981)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Center(
                  child: Text(
                    "Email",
                    style: GoogleFonts.plusJakartaSans(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 12,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRoleToggle() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          "I am registering as a:",
          style: GoogleFonts.plusJakartaSans(
            color: const Color(0xFF8A958F),
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: ChoiceChip(
                label: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: const [
                    Icon(Icons.person, size: 16),
                    SizedBox(width: 6),
                    Text("Client"),
                  ],
                ),
                selected: _selectedRole == 'client',
                selectedColor: const Color(0xFF10B981),
                backgroundColor: const Color(0xFF0E1110),
                labelStyle: TextStyle(
                  color: _selectedRole == 'client' ? Colors.white : Colors.grey,
                  fontWeight: FontWeight.bold,
                ),
                onSelected: (bool selected) {
                  if (selected) setState(() => _selectedRole = 'client');
                },
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: ChoiceChip(
                label: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: const [
                    Icon(Icons.handyman, size: 16),
                    SizedBox(width: 6),
                    Text("Fundi"),
                  ],
                ),
                selected: _selectedRole == 'fundi',
                selectedColor: const Color(0xFF10B981),
                backgroundColor: const Color(0xFF0E1110),
                labelStyle: TextStyle(
                  color: _selectedRole == 'fundi' ? Colors.white : Colors.grey,
                  fontWeight: FontWeight.bold,
                ),
                onSelected: (bool selected) {
                  if (selected) setState(() => _selectedRole = 'fundi');
                },
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildLoginCard() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: const Color(0xFF181C1A),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFF252E29)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            "Welcome Back",
            style: GoogleFonts.plusJakartaSans(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            "Sign in to your K-Fundi account",
            style: GoogleFonts.plusJakartaSans(
              color: const Color(0xFF8A958F),
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 18),
          _buildMethodToggle(),
          const SizedBox(height: 20),
          if (_selectedMethod == AuthMethod.phone) ...[
            if (!_otpSent) ...[
              _buildTextField(
                "Phone Number (e.g. 0712345678)",
                Icons.phone_outlined,
                controller: _phoneController,
                isNumber: true,
              ),
              const SizedBox(height: 20),
              _buildPrimaryButton("SEND OTP CODE", _sendOtp),
            ] else ...[
              _buildTextField(
                "Enter 6-Digit OTP",
                Icons.security_outlined,
                controller: _otpController,
                isNumber: true,
              ),
              const SizedBox(height: 20),
              _buildPrimaryButton("VERIFY & LOG IN", _verifyOtpAndLogin),
              TextButton(
                onPressed: () => setState(() => _otpSent = false),
                child: Text(
                  "Change phone number",
                  style: GoogleFonts.plusJakartaSans(
                    color: const Color(0xFF8A958F),
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ] else ...[
            _buildTextField(
              "Email Address",
              Icons.email_outlined,
              controller: _emailController,
            ),
            const SizedBox(height: 12),
            _buildTextField(
              "Password",
              Icons.lock_outline,
              controller: _passwordController,
              isPassword: true,
            ),
            const SizedBox(height: 20),
            _buildPrimaryButton("LOG IN", _loginWithEmail),
          ],
          const SizedBox(height: 16),
          TextButton(
            onPressed: _flipCard,
            child: Text(
              "Don't have an account? Sign Up",
              style: GoogleFonts.plusJakartaSans(
                color: const Color(0xFF10B981),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRegisterCard() {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: const Color(0xFF181C1A),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFF10B981).withOpacity(0.4)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            "Create Account",
            style: GoogleFonts.plusJakartaSans(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            "Register as a Client or Fundi",
            style: GoogleFonts.plusJakartaSans(
              color: const Color(0xFF8A958F),
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 18),
          _buildRoleToggle(),
          const SizedBox(height: 16),
          _buildMethodToggle(),
          const SizedBox(height: 20),
          _buildTextField(
            "Full Name",
            Icons.person_outline,
            controller: _nameController,
          ),
          const SizedBox(height: 12),
          if (_selectedMethod == AuthMethod.phone) ...[
            if (!_otpSent) ...[
              _buildTextField(
                "Phone Number (e.g. 0712345678)",
                Icons.phone_outlined,
                controller: _phoneController,
                isNumber: true,
              ),
              const SizedBox(height: 20),
              _buildPrimaryButton("SEND OTP CODE", _sendOtp),
            ] else ...[
              _buildTextField(
                "Enter 6-Digit OTP",
                Icons.security_outlined,
                controller: _otpController,
                isNumber: true,
              ),
              const SizedBox(height: 20),
              _buildPrimaryButton("VERIFY & REGISTER", _verifyOtpAndLogin),
            ],
          ] else ...[
            _buildTextField(
              "Email Address",
              Icons.email_outlined,
              controller: _emailController,
            ),
            const SizedBox(height: 12),
            _buildTextField(
              "Password",
              Icons.lock_outline,
              controller: _passwordController,
              isPassword: true,
            ),
            const SizedBox(height: 20),
            _buildPrimaryButton("CREATE ACCOUNT", _registerWithEmail),
          ],
          const SizedBox(height: 16),
          TextButton(
            onPressed: _flipCard,
            child: Text(
              "Already have an account? Log In",
              style: GoogleFonts.plusJakartaSans(
                color: const Color(0xFF10B981),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPrimaryButton(String label, VoidCallback onPressed) {
    return SizedBox(
      height: 48,
      child: ElevatedButton(
        onPressed: _isLoading ? null : onPressed,
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF10B981),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        child: _isLoading
            ? const SizedBox(
                height: 20,
                width: 20,
                child: CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 2,
                ),
              )
            : Text(
                label,
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
      ),
    );
  }

  Widget _buildTextField(
    String label,
    IconData icon, {
    required TextEditingController controller,
    bool isPassword = false,
    bool isNumber = false,
  }) {
    return TextField(
      controller: controller,
      obscureText: isPassword,
      keyboardType: isNumber ? TextInputType.phone : TextInputType.text,
      style: GoogleFonts.plusJakartaSans(color: Colors.white),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: GoogleFonts.plusJakartaSans(
          color: const Color(0xFF8A958F),
          fontSize: 13,
        ),
        prefixIcon: Icon(icon, color: const Color(0xFF10B981), size: 20),
        filled: true,
        fillColor: const Color(0xFF0E1110),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFF252E29)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFF10B981)),
        ),
      ),
    );
  }
}
