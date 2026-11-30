import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';

import '../services/database_service.dart';
import '../models/user_model.dart';
import '../models/booking_model.dart';
import 'auth_flip_screen.dart';
import 'booking_form_screen.dart';
import 'active_job_screen.dart';
import 'admin_screen.dart';
import 'fundi_home_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final _auth = FirebaseAuth.instance;
  final _dbService = DatabaseService();
  UserModel? _currentUser;
  bool _isLoading = true;
  StreamSubscription<List<BookingModel>>? _unratedSubscription;
  bool _isRatingModalShowing = false;

  final List<Map<String, dynamic>> _serviceCategories = const [
    {"name": "Electrical & Wiring", "icon": Icons.bolt},
    {"name": "Plumbing & Drainage", "icon": Icons.water_drop},
    {"name": "Carpentry & Furniture", "icon": Icons.carpenter},
    {"name": "Appliance Repair", "icon": Icons.kitchen},
    {"name": "Cleaning Services", "icon": Icons.cleaning_services},
    {"name": "Painting & Decor", "icon": Icons.format_paint},
    {"name": "HVAC & AC Service", "icon": Icons.ac_unit},
    {"name": "Roofing & Leaks", "icon": Icons.roofing},
    {"name": "Masonry & Tiling", "icon": Icons.foundation},
    {"name": "Gardening & Lawn", "icon": Icons.grass},
    {"name": "CCTV & Security", "icon": Icons.videocam},
    {"name": "Locksmith Services", "icon": Icons.key},
  ];

  @override
  void initState() {
    super.initState();
    _loadUserProfile();
  }

  @override
  void dispose() {
    _unratedSubscription?.cancel();
    super.dispose();
  }

  Future<void> _loadUserProfile() async {
    try {
      final user = _auth.currentUser;
      if (user != null) {
        final profile = await _dbService.getUserProfile(user.uid);
        if (!mounted) return;

        setState(() {
          _currentUser = profile;
          _isLoading = false;
        });

        if (profile?.role == 'client') {
          _listenForUnratedBookings(user.uid);
        }
      } else {
        _navigateToAuth();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            "Error loading profile: ${e.toString()}",
            style: GoogleFonts.plusJakartaSans(),
          ),
          backgroundColor: Colors.redAccent,
        ),
      );
    }
  }

  void _listenForUnratedBookings(String clientId) {
    _unratedSubscription?.cancel();
    _unratedSubscription = _dbService
        .getUnratedCompletedBookings(clientId)
        .listen((unratedBookings) {
      if (unratedBookings.isNotEmpty && !_isRatingModalShowing && mounted) {
        _showMandatoryRatingModal(unratedBookings.first);
      }
    });
  }

  void _showMandatoryRatingModal(BookingModel booking) {
    _isRatingModalShowing = true;
    double selectedRating = 5.0;
    final reviewController = TextEditingController();

    showModalBottomSheet(
      context: context,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: const Color(0xFF181C1A),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (modalContext) {
        return PopScope(
          canPop: false,
          child: StatefulBuilder(
            builder: (context, setModalState) {
              return Padding(
                padding: EdgeInsets.only(
                  bottom: MediaQuery.of(context).viewInsets.bottom + 24,
                  top: 24,
                  left: 24,
                  right: 24,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.stars_rounded,
                      color: Colors.amber,
                      size: 48,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      "Rate Your Service",
                      style: GoogleFonts.plusJakartaSans(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      "Please rate ${booking.fundiName ?? 'the artisan'} for ${booking.serviceType}",
                      textAlign: TextAlign.center,
                      style: GoogleFonts.plusJakartaSans(
                        color: const Color(0xFF8A958F),
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(5, (index) {
                        final starValue = index + 1.0;
                        return IconButton(
                          icon: Icon(
                            index < selectedRating
                                ? Icons.star
                                : Icons.star_border,
                            color: Colors.amber,
                            size: 32,
                          ),
                          onPressed: () {
                            setModalState(() {
                              selectedRating = starValue;
                            });
                          },
                        );
                      }),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: reviewController,
                      style: GoogleFonts.plusJakartaSans(color: Colors.white),
                      decoration: InputDecoration(
                        hintText: "Write a short feedback (optional)...",
                        hintStyle: GoogleFonts.plusJakartaSans(
                          color: const Color(0xFF5A655F),
                        ),
                        filled: true,
                        fillColor: const Color(0xFF0E1110),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(10),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF10B981),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        onPressed: () async {
                          if (booking.fundiId == null) return;
                          
                          // Close sheet first to avoid double submit/unmounted issues
                          Navigator.of(modalContext).pop();
                          _isRatingModalShowing = false;

                          await _dbService.submitRating(
                            bookingId: booking.id,
                            fundiId: booking.fundiId!,
                            rating: selectedRating,
                            review: reviewController.text.trim(),
                          );
                        },
                        child: Text(
                          "Submit Rating",
                          style: GoogleFonts.plusJakartaSans(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        );
      },
    ).then((_) {
      _isRatingModalShowing = false;
      reviewController.dispose();
    });
  }

  void _navigateToAuth() {
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (context) => const AuthFlipScreen()),
    );
  }

  void _showProfileModal() {
    final displayName = _currentUser?.name ?? "K-Fundi User";
    final email =
        _currentUser?.email ?? _auth.currentUser?.email ?? "No email provided";
    final role = _currentUser?.role.toUpperCase() ?? "CLIENT";

    showModalBottomSheet(
      context: context,
      backgroundColor: const Color(0xFF181C1A),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (bottomSheetContext) {
        return Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFF252E29),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(height: 20),
              CircleAvatar(
                radius: 36,
                backgroundColor: const Color(0xFF10B981),
                child: Text(
                  displayName.isNotEmpty ? displayName[0].toUpperCase() : "U",
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 28,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Text(
                displayName,
                style: GoogleFonts.plusJakartaSans(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 4),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981).withOpacity(0.15),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  role,
                  style: GoogleFonts.plusJakartaSans(
                    color: const Color(0xFF10B981),
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const SizedBox(height: 16),
              ListTile(
                leading: const Icon(Icons.email_outlined, color: Colors.grey),
                title: Text(
                  email,
                  style: GoogleFonts.plusJakartaSans(color: Colors.white),
                ),
              ),
              const Divider(color: Color(0xFF252E29)),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  icon: const Icon(Icons.logout, color: Colors.white),
                  label: Text(
                    "Log Out",
                    style: GoogleFonts.plusJakartaSans(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.redAccent.shade700,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  onPressed: () async {
                    Navigator.pop(bottomSheetContext);
                    await _auth.signOut();
                    if (mounted) _navigateToAuth();
                  },
                ),
              ),
              const SizedBox(height: 12),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        backgroundColor: Color(0xFF0E1110),
        body: Center(
          child: CircularProgressIndicator(color: Color(0xFF10B981)),
        ),
      );
    }

    if (_currentUser == null) {
      return Scaffold(
        backgroundColor: const Color(0xFF0E1110),
        body: Center(
          child: Text(
            "User profile not found.",
            style: GoogleFonts.plusJakartaSans(color: Colors.white),
          ),
        ),
      );
    }

    if (_currentUser!.role == 'admin') return const AdminScreen();

    if (_currentUser!.role == 'fundi' && !_currentUser!.isApproved) {
      return Scaffold(
        backgroundColor: const Color(0xFF0E1110),
        appBar: AppBar(
          backgroundColor: const Color(0xFF181C1A),
          elevation: 0,
          title: Text(
            "Approval Pending",
            style: GoogleFonts.plusJakartaSans(
              color: Colors.white,
              fontWeight: FontWeight.bold,
            ),
          ),
          actions: [
            IconButton(
              icon: const Icon(Icons.logout, color: Colors.white),
              onPressed: () async {
                await _auth.signOut();
                if (mounted) _navigateToAuth();
              },
              tooltip: "Log Out",
            ),
          ],
        ),
        body: Padding(
          padding: const EdgeInsets.all(24.0),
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
              Text(
                "Account Waiting for Admin Approval",
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 12),
              Text(
                "Your application details and documents are under review. An admin will verify your profile shortly.",
                textAlign: TextAlign.center,
                style: GoogleFonts.plusJakartaSans(
                  color: const Color(0xFF8A958F),
                  fontSize: 14,
                ),
              ),
              const SizedBox(height: 32),
              ElevatedButton.icon(
                onPressed: () async {
                  await _auth.signOut();
                  if (mounted) _navigateToAuth();
                },
                icon: const Icon(Icons.logout),
                label: Text(
                  "Log Out / Switch Account",
                  style: GoogleFonts.plusJakartaSans(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red.shade900,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 12,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    }

    if (_currentUser!.role == 'fundi') {
      return FundiHomeScreen(currentUser: _currentUser!);
    }

    return Scaffold(
      backgroundColor: const Color(0xFF0E1110),
      appBar: AppBar(
        backgroundColor: const Color(0xFF181C1A),
        elevation: 0,
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: const Color(0xFF10B981),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Icon(
                Icons.build_circle,
                color: Colors.white,
                size: 18,
              ),
            ),
            const SizedBox(width: 10),
            Text(
              "K-FUNDI",
              style: GoogleFonts.plusJakartaSans(
                fontWeight: FontWeight.bold,
                color: Colors.white,
                fontSize: 18,
                letterSpacing: 0.8,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.person_outline, color: Colors.white),
            tooltip: "My Account",
            onPressed: _showProfileModal,
          ),
        ],
      ),
      body: _buildClientUI(),
    );
  }

  Widget _buildClientUI() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(20.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Hero Banner
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF181C1A), Color(0xFF222B26)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFF252E29)),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "Welcome, ${_currentUser?.name ?? 'Client'}",
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 22,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  "Verified, skilled artisans ready for your home and site fixes.",
                  style: GoogleFonts.plusJakartaSans(
                    color: const Color(0xFF8A958F),
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (context) => const BookingFormScreen(),
                      ),
                    );
                  },
                  icon: const Icon(Icons.add_task_rounded),
                  label: Text(
                    "Request a Service",
                    style: GoogleFonts.plusJakartaSans(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF10B981),
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 12,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),

          // Categories Grid
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                "EXPLORE SERVICES",
                style: GoogleFonts.plusJakartaSans(
                  color: const Color(0xFF8A958F),
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 0.8,
                ),
              ),
              Text(
                "${_serviceCategories.length} Categories",
                style: GoogleFonts.plusJakartaSans(
                  color: const Color(0xFF10B981),
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 0.85,
            ),
            itemCount: _serviceCategories.length,
            itemBuilder: (context, index) {
              final cat = _serviceCategories[index];
              return _buildServiceGridTile(
                cat["name"] as String,
                cat["icon"] as IconData,
              );
            },
          ),

          const SizedBox(height: 28),

          // Active Requests Stream
          Text(
            "YOUR ACTIVE REQUESTS",
            style: GoogleFonts.plusJakartaSans(
              color: const Color(0xFF8A958F),
              fontSize: 12,
              fontWeight: FontWeight.bold,
              letterSpacing: 0.8,
            ),
          ),
          const SizedBox(height: 12),

          StreamBuilder<List<BookingModel>>(
            stream: _dbService.getActiveClientBookings(_currentUser!.uid),
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(
                  child: Padding(
                    padding: EdgeInsets.all(32),
                    child: CircularProgressIndicator(color: Color(0xFF10B981)),
                  ),
                );
              }

              if (!snapshot.hasData || snapshot.data!.isEmpty) {
                return Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: const Color(0xFF181C1A),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFF252E29)),
                  ),
                  child: Text(
                    "You have no pending or active service requests.",
                    textAlign: TextAlign.center,
                    style: GoogleFonts.plusJakartaSans(
                      color: const Color(0xFF8A958F),
                      fontSize: 13,
                    ),
                  ),
                );
              }

              final requests = snapshot.data!;
              return ListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: requests.length,
                itemBuilder: (context, index) {
                  final request = requests[index];
                  final isAccepted = request.status != 'pending';

                  return Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    color: const Color(0xFF181C1A),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                      side: const BorderSide(color: Color(0xFF252E29)),
                    ),
                    child: ListTile(
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (context) => ActiveJobScreen(
                              bookingId: request.id,
                              isFundi: false,
                            ),
                          ),
                        );
                      },
                      title: Text(
                        request.serviceType,
                        style: GoogleFonts.plusJakartaSans(
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                      subtitle: Text(
                        request.description,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.plusJakartaSans(
                          color: const Color(0xFF8A958F),
                          fontSize: 12,
                        ),
                      ),
                      trailing: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: isAccepted
                              ? const Color(0xFF10B981).withOpacity(0.15)
                              : Colors.amber.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          request.status.toUpperCase(),
                          style: GoogleFonts.plusJakartaSans(
                            color: isAccepted
                                ? const Color(0xFF10B981)
                                : Colors.amber,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          ),
          const SizedBox(height: 40),
          _buildFooter(),
        ],
      ),
    );
  }

  Widget _buildServiceGridTile(String label, IconData icon) {
    return GestureDetector(
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) => BookingFormScreen(initialService: label),
          ),
        );
      },
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        decoration: BoxDecoration(
          color: const Color(0xFF181C1A),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: const Color(0xFF252E29)),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, color: const Color(0xFF10B981), size: 24),
            const SizedBox(height: 6),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              "Get Quotes",
              style: GoogleFonts.plusJakartaSans(
                fontSize: 10,
                color: const Color(0xFF8A958F),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFooter() {
    return Center(
      child: Column(
        children: [
          const Divider(color: Color(0xFF252E29)),
          const SizedBox(height: 12),
          Text(
            "K-FUNDI • Negotiated Service Marketplace",
            style: GoogleFonts.plusJakartaSans(
              fontSize: 12,
              color: const Color(0xFF8A958F),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            "Need help? Contact support@kfundi.com",
            style: GoogleFonts.plusJakartaSans(
              fontSize: 11,
              color: const Color(0xFF5A655F),
            ),
          ),
        ],
      ),
    );
  }
}