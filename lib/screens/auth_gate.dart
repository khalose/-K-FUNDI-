import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/user_model.dart';
import 'landing_screen.dart';
import 'home_screen.dart';
import 'fundi_home_screen.dart';
import 'onboarding_screen.dart';

class AuthGate extends StatelessWidget {
  const AuthGate({super.key});

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.authStateChanges(),
      builder: (context, snapshot) {
        // 1. User is not logged in -> Show Landing / Auth Flip Screen
        if (!snapshot.hasData || snapshot.data == null) {
          return const LandingScreen();
        }

        final user = snapshot.data!;

        // 2. User is authenticated -> Fetch Firestore profile to determine role & onboarding
        return StreamBuilder<DocumentSnapshot>(
          stream: FirebaseFirestore.instance
              .collection('users')
              .doc(user.uid)
              .snapshots(),
          builder: (context, userSnapshot) {
            // Handle Stream errors
            if (userSnapshot.hasError) {
              return Scaffold(
                backgroundColor: const Color(0xFF0E1110),
                body: Center(
                  child: Text(
                    "Error loading profile: ${userSnapshot.error}",
                    style: const TextStyle(color: Colors.redAccent),
                  ),
                ),
              );
            }

            // Loading state with dark theme consistency
            if (userSnapshot.connectionState == ConnectionState.waiting) {
              return const Scaffold(
                backgroundColor: Color(0xFF0E1110),
                body: Center(
                  child: CircularProgressIndicator(color: Color(0xFF10B981)),
                ),
              );
            }

            // Document doesn't exist yet -> Send to Onboarding
            if (!userSnapshot.hasData || !userSnapshot.data!.exists) {
              return const OnboardingScreen();
            }

            final userData = userSnapshot.data!.data() as Map<String, dynamic>?;

            if (userData == null) {
              return const OnboardingScreen();
            }

            // Ensure the uid is populated in the map if it wasn't explicitly saved
            userData['uid'] ??= user.uid;

            final String role = userData['role'] ?? 'client';
            final bool isOnboarded = userData['isOnboarded'] ?? false;
            final bool isApproved = userData['isApproved'] ?? false;

            // 3. Routing Logic
            if (role == 'fundi') {
              if (!isOnboarded) {
                return const OnboardingScreen();
              }

              // Guard: If fundi is not approved by admin, show pending screen
              if (!isApproved) {
                return const _PendingApprovalScreen();
              }

              // Parse user model correctly using 1 argument
              final currentUser = UserModel.fromMap(userData);
              return FundiHomeScreen(currentUser: currentUser);
            } else {
              // Client or Admin route (Handled inside HomeScreen)
              return const HomeScreen();
            }
          },
        );
      },
    );
  }
}

/// A clean, locked pending screen for Fundis waiting for admin verification
class _PendingApprovalScreen extends StatelessWidget {
  const _PendingApprovalScreen();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0E1110),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.amber.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.hourglass_top_rounded,
                  size: 64,
                  color: Colors.amber,
                ),
              ),
              const SizedBox(height: 24),
              const Text(
                'Account Pending Approval',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'Your Fundi application is currently under review by our admin team. You will gain access to job requests once approved.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey, fontSize: 14, height: 1.5),
              ),
              const SizedBox(height: 32),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.redAccent.withOpacity(0.15),
                    foregroundColor: Colors.redAccent,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: () async {
                    await FirebaseAuth.instance.signOut();
                  },
                  icon: const Icon(Icons.logout),
                  label: const Text(
                    'Sign Out',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
