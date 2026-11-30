import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../models/user_model.dart';
import '../services/database_service.dart';
import 'auth_flip_screen.dart';
import 'admin_fundi_details_screen.dart';

class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen> {
  final DatabaseService _dbService = DatabaseService();

  Future<void> _logout() async {
    await FirebaseAuth.instance.signOut();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const AuthFlipScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        backgroundColor: const Color(0xFF0E1110),
        appBar: AppBar(
          title: Text(
            "Admin Dashboard",
            style: GoogleFonts.plusJakartaSans(color: Colors.white),
          ),
          backgroundColor: const Color(0xFF181C1A),
          actions: [
            IconButton(
              icon: const Icon(Icons.logout, color: Colors.white),
              tooltip: "Logout",
              onPressed: _logout,
            ),
          ],
          bottom: TabBar(
            indicatorColor: const Color(0xFF10B981),
            labelColor: const Color(0xFF10B981),
            unselectedLabelColor: Colors.grey,
            tabs: const [
              Tab(icon: Icon(Icons.how_to_reg), text: "Pending Review"),
              Tab(icon: Icon(Icons.analytics_outlined), text: "System Reports"),
            ],
          ),
        ),
        body: TabBarView(
          children: [_buildPendingApplicationsTab(), _buildSystemReportsTab()],
        ),
      ),
    );
  }

  // TAB 1: Pending Applications (Original Functionality)
  Widget _buildPendingApplicationsTab() {
    return StreamBuilder<List<UserModel>>(
      stream: _dbService.getPendingFundis(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(color: Color(0xFF10B981)),
          );
        }

        if (snapshot.hasError) {
          return Center(
            child: Text(
              "Error loading data: ${snapshot.error}",
              style: const TextStyle(color: Colors.red),
            ),
          );
        }

        final pendingFundis = snapshot.data ?? [];

        if (pendingFundis.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: const [
                Icon(
                  Icons.check_circle_outline,
                  size: 64,
                  color: Color(0xFF10B981),
                ),
                SizedBox(height: 16),
                Text(
                  "No pending applications",
                  style: TextStyle(fontSize: 18, color: Colors.grey),
                ),
              ],
            ),
          );
        }

        return ListView.builder(
          padding: const EdgeInsets.all(16),
          itemCount: pendingFundis.length,
          itemBuilder: (context, index) {
            final fundi = pendingFundis[index];
            final exp = fundi.metadata['yearsExperience'] ?? 'N/A';
            final loc = fundi.metadata['primaryLocation'] ?? 'N/A';

            return Card(
              color: const Color(0xFF181C1A),
              margin: const EdgeInsets.only(bottom: 16),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          fundi.name,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.orange.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: const Text(
                            "Pending Review",
                            style: TextStyle(
                              color: Colors.orange,
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      "Email: ${fundi.email}",
                      style: const TextStyle(color: Colors.grey),
                    ),
                    Text(
                      "Phone: ${fundi.phoneNumber}",
                      style: const TextStyle(color: Colors.grey),
                    ),
                    Text(
                      "Location: $loc | Experience: $exp yrs",
                      style: const TextStyle(color: Colors.grey),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF10B981),
                          foregroundColor: Colors.white,
                        ),
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) =>
                                  AdminFundiDetailsScreen(fundi: fundi),
                            ),
                          );
                        },
                        child: const Text("Review Application"),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  // TAB 2: System Reports & Real-Time Analytics
  Widget _buildSystemReportsTab() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            "Platform Summary",
            style: GoogleFonts.plusJakartaSans(
              fontSize: 20,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 16),

          // StreamBuilder counting users dynamically from Firestore
          StreamBuilder<QuerySnapshot>(
            stream: FirebaseFirestore.instance.collection('users').snapshots(),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(
                  child: CircularProgressIndicator(color: Color(0xFF10B981)),
                );
              }

              final docs = snapshot.data?.docs ?? [];
              final totalUsers = docs.length;

              int totalClients = 0;
              int totalFundis = 0;
              int phoneAuthCount = 0;
              int emailAuthCount = 0;

              for (var doc in docs) {
                final data = doc.data() as Map<String, dynamic>;

                // Count Roles
                final role = data['role'] ?? 'client';
                if (role == 'client') {
                  totalClients++;
                } else if (role == 'fundi') {
                  totalFundis++;
                }

                // Count Sign-Up Method
                final phone = (data['phoneNumber'] ?? '').toString();
                if (phone.isNotEmpty) {
                  phoneAuthCount++;
                } else {
                  emailAuthCount++;
                }
              }

              return Column(
                children: [
                  // KPI Cards Grid
                  GridView.count(
                    crossAxisCount: 2,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    children: [
                      _buildMetricCard(
                        "Total Registered",
                        "$totalUsers",
                        Icons.people_outline,
                        const Color(0xFF10B981),
                      ),
                      _buildMetricCard(
                        "Clients",
                        "$totalClients",
                        Icons.person_outline,
                        Colors.blueAccent,
                      ),
                      _buildMetricCard(
                        "Fundis",
                        "$totalFundis",
                        Icons.handyman_outlined,
                        Colors.orangeAccent,
                      ),
                      _buildMetricCard(
                        "Phone / OTP Users",
                        "$phoneAuthCount",
                        Icons.phone_android_outlined,
                        Colors.purpleAccent,
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),

                  // Detail Breakdown Card
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: const Color(0xFF181C1A),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFF252E29)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          "Authentication Breakdown",
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 12),
                        _buildStatRow(
                          "Phone / OTP Registrations",
                          "$phoneAuthCount",
                        ),
                        const Divider(color: Color(0xFF252E29)),
                        _buildStatRow(
                          "Email / Password Registrations",
                          "$emailAuthCount",
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildMetricCard(
    String title,
    String value,
    IconData icon,
    Color accentColor,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF181C1A),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF252E29)),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: accentColor, size: 28),
          const SizedBox(height: 8),
          Text(
            value,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            textAlign: TextAlign.center,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 12,
              color: Colors.grey,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4.0),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: GoogleFonts.plusJakartaSans(
              color: Colors.grey,
              fontSize: 14,
            ),
          ),
          Text(
            value,
            style: GoogleFonts.plusJakartaSans(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }
}
