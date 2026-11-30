import 'dart:io';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:image_picker/image_picker.dart';

import '../models/user_model.dart';
import '../services/database_service.dart';
import 'home_screen.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _formKey = GlobalKey<FormState>();

  // Controllers
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _idNumberController = TextEditingController();
  final _experienceController = TextEditingController();
  final _locationController = TextEditingController();
  final _certificationsController = TextEditingController();
  final _bioController = TextEditingController();

  final DatabaseService _dbService = DatabaseService();
  final ImagePicker _picker = ImagePicker();

  bool _isSubmitting = false;
  int _currentStep = 0;

  // Image Files
  File? _profileImage;
  File? _idDocumentImage;

  final List<String> _selectedSkills = [];

  final List<String> _availableTrades = const [
    'Plumbing',
    'Electrical',
    'Carpentry',
    'Masonry',
    'Painting',
    'Cleaning',
    'Roofing',
    'Appliance Repair',
  ];

  @override
  void initState() {
    super.initState();
    _prefillUserData();
  }

  void _prefillUserData() {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      if (user.displayName != null && user.displayName!.isNotEmpty) {
        _nameController.text = user.displayName!;
      }
      if (user.email != null && user.email!.isNotEmpty) {
        _emailController.text = user.email!;
      }
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _idNumberController.dispose();
    _experienceController.dispose();
    _locationController.dispose();
    _certificationsController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  // --- IMAGE PICKER HELPERS ---
  Future<void> _pickProfileImage() async {
    final XFile? image = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 80,
    );
    if (image != null) {
      setState(() => _profileImage = File(image.path));
    }
  }

  Future<void> _pickIdDocumentImage() async {
    final XFile? image = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
    );
    if (image != null) {
      setState(() => _idDocumentImage = File(image.path));
    }
  }

  Future<void> _submitProfile() async {
    if (!_formKey.currentState!.validate()) return;

    final firebaseUser = FirebaseAuth.instance.currentUser;
    if (firebaseUser == null) return;

    if (_selectedSkills.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Select at least one trade skill")),
      );
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final user = UserModel(
        uid: firebaseUser.uid,
        phoneNumber: firebaseUser.phoneNumber ?? '',
        email: _emailController.text.trim().isNotEmpty
            ? _emailController.text.trim()
            : (firebaseUser.email ?? ''),
        name: _nameController.text.trim().isNotEmpty
            ? _nameController.text.trim()
            : (firebaseUser.displayName ?? 'Fundi User'),
        role: 'fundi',
        profilePicUrl: _profileImage?.path ?? firebaseUser.photoURL ?? '',
        createdAt: DateTime.now(),
        isOnboarded: true,
        isApproved: false, // Requires admin review
        idNumber: _idNumberController.text.trim(),
        nationalIdImageUrl: _idDocumentImage?.path ?? '',
        skills: _selectedSkills,
        rating: 5.0,
        isAvailable: true,
        bio: _bioController.text.trim(),
        metadata: {
          'yearsExperience': _experienceController.text.trim(),
          'primaryLocation': _locationController.text.trim(),
          'certifications': _certificationsController.text.trim(),
        },
      );

      await _dbService.createUserProfile(user);

      if (!mounted) return;

      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => const HomeScreen()),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Error setting up profile: $e")));
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Fundi Registration"),
        centerTitle: true,
      ),
      body: _isSubmitting
          ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(color: Color(0xFF10B981)),
                  SizedBox(height: 16),
                  Text(
                    "Setting up your Fundi account...",
                    style: TextStyle(color: Color(0xFF8A958F)),
                  ),
                ],
              ),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildHeader(),
                    const SizedBox(height: 20),
                    _buildProfileImagePicker(),
                    const SizedBox(height: 20),
                    _buildStepIndicator(),
                    const SizedBox(height: 24),
                    if (_currentStep == 0) _buildBasicInfoSection(),
                    if (_currentStep == 1) _buildFundiVerificationSection(),
                    const SizedBox(height: 32),
                    _buildActionButtons(),
                  ],
                ),
              ),
            ),
    );
  }

  Widget _buildHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: const [
        Text(
          "Artisan Verification",
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
        ),
        SizedBox(height: 6),
        Text(
          "Complete your profile and credentials for verification.",
          style: TextStyle(color: Color(0xFF8A958F), fontSize: 14),
        ),
      ],
    );
  }

  Widget _buildProfileImagePicker() {
    return Center(
      child: Stack(
        children: [
          CircleAvatar(
            radius: 50,
            backgroundColor: const Color(0xFF1E2220),
            backgroundImage: _profileImage != null
                ? FileImage(_profileImage!)
                : null,
            child: _profileImage == null
                ? const Icon(Icons.person, size: 50, color: Color(0xFF8A958F))
                : null,
          ),
          Positioned(
            bottom: 0,
            right: 0,
            child: GestureDetector(
              onTap: _pickProfileImage,
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: const BoxDecoration(
                  color: Color(0xFF10B981),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.camera_alt,
                  color: Colors.white,
                  size: 18,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStepIndicator() {
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 4,
            decoration: BoxDecoration(
              color: const Color(0xFF10B981),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Container(
            height: 4,
            decoration: BoxDecoration(
              color: _currentStep == 1
                  ? const Color(0xFF10B981)
                  : const Color(0xFF2C3531),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBasicInfoSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          "Personal Details",
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _nameController,
          decoration: const InputDecoration(
            labelText: "Full Legal Name",
            hintText: "As displayed on National ID",
            border: OutlineInputBorder(),
            prefixIcon: Icon(Icons.person_outline),
          ),
          validator: (value) {
            if (value == null || value.trim().isEmpty) {
              return "Full name is required";
            }
            return null;
          },
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _emailController,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(
            labelText: "Email Address",
            hintText: "example@domain.com",
            border: OutlineInputBorder(),
            prefixIcon: Icon(Icons.email_outlined),
          ),
          validator: (value) {
            if (value == null || !value.contains('@')) {
              return "Enter a valid email address";
            }
            return null;
          },
        ),
      ],
    );
  }

  Widget _buildFundiVerificationSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          "Legal & Trade Credentials",
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _idNumberController,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: "National ID / Passport Number",
            border: OutlineInputBorder(),
            prefixIcon: Icon(Icons.badge_outlined),
          ),
          validator: (value) {
            if (value == null || value.trim().length < 6) {
              return "Enter a valid National ID number";
            }
            return null;
          },
        ),
        const SizedBox(height: 16),
        // ID Document Picker Container
        GestureDetector(
          onTap: _pickIdDocumentImage,
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF1E2220),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: _idDocumentImage != null
                    ? const Color(0xFF10B981)
                    : const Color(0xFF2C3531),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  _idDocumentImage != null
                      ? Icons.check_circle
                      : Icons.upload_file,
                  color: _idDocumentImage != null
                      ? const Color(0xFF10B981)
                      : const Color(0xFF8A958F),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    _idDocumentImage != null
                        ? "ID Document Selected"
                        : "Upload Photo of National ID / Passport",
                    style: TextStyle(
                      color: _idDocumentImage != null
                          ? Colors.white
                          : const Color(0xFF8A958F),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: TextFormField(
                controller: _experienceController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: "Experience (Years)",
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.work_history_outlined),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return "Required";
                  }
                  return null;
                },
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: TextFormField(
                controller: _locationController,
                decoration: const InputDecoration(
                  labelText: "Base Location",
                  hintText: "e.g. Westlands",
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.location_on_outlined),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return "Required";
                  }
                  return null;
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        const Text(
          "Primary Skill Set (Select all that apply)",
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _availableTrades.map((skill) {
            final selected = _selectedSkills.contains(skill);
            return FilterChip(
              label: Text(skill),
              selected: selected,
              selectedColor: const Color(0xFF10B981),
              checkmarkColor: Colors.white,
              onSelected: (value) {
                setState(() {
                  if (value) {
                    _selectedSkills.add(skill);
                  } else {
                    _selectedSkills.remove(skill);
                  }
                });
              },
            );
          }).toList(),
        ),
        const SizedBox(height: 20),
        TextFormField(
          controller: _certificationsController,
          decoration: const InputDecoration(
            labelText: "Certifications / License Nos. (Optional)",
            hintText: "e.g. EPRA License, NITA Grade 1",
            border: OutlineInputBorder(),
            prefixIcon: Icon(Icons.card_membership_outlined),
          ),
        ),
        const SizedBox(height: 16),
        TextFormField(
          controller: _bioController,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: "Summary of Work & Bio",
            hintText: "Briefly describe your experience and equipment...",
            border: OutlineInputBorder(),
          ),
          validator: (value) {
            if (value == null || value.trim().length < 10) {
              return "Please provide a short description (at least 10 chars)";
            }
            return null;
          },
        ),
      ],
    );
  }

  Widget _buildActionButtons() {
    if (_currentStep == 0) {
      return SizedBox(
        width: double.infinity,
        height: 48,
        child: ElevatedButton(
          onPressed: () {
            if (_formKey.currentState!.validate()) {
              setState(() => _currentStep = 1);
            }
          },
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF10B981),
          ),
          child: const Text(
            "Next: Professional Details",
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
          ),
        ),
      );
    }

    return Row(
      children: [
        Expanded(
          child: OutlinedButton(
            onPressed: () => setState(() => _currentStep = 0),
            child: const Text("Back"),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: ElevatedButton(
            onPressed: _submitProfile,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF10B981),
            ),
            child: const Text(
              "Submit Application",
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
