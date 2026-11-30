import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/user_model.dart';
import '../services/database_service.dart';

class AdminFundiDetailsScreen extends StatefulWidget {
  final UserModel fundi;

  const AdminFundiDetailsScreen({super.key, required this.fundi});

  @override
  State<AdminFundiDetailsScreen> createState() =>
      _AdminFundiDetailsScreenState();
}

class _AdminFundiDetailsScreenState extends State<AdminFundiDetailsScreen> {
  final _dbService = DatabaseService();
  final _reasonController = TextEditingController();
  bool _isProcessing = false;

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  void _approve() async {
    setState(() => _isProcessing = true);
    try {
      await _dbService.approveFundi(widget.fundi.uid);
      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("${widget.fundi.name} approved successfully."),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isProcessing = false);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text("Error approving artisan: $e")));
      }
    }
  }

  void _showRejectDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF181C1A),
        title: Text(
          "Reject Application",
          style: GoogleFonts.plusJakartaSans(color: Colors.white),
        ),
        content: TextField(
          controller: _reasonController,
          style: const TextStyle(color: Colors.white),
          decoration: const InputDecoration(
            hintText: "Enter rejection reason for Fundi...",
            hintStyle: TextStyle(color: Colors.grey),
          ),
          maxLines: 3,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent),
            onPressed: () async {
              if (_reasonController.text.trim().isEmpty) return;

              Navigator.pop(context);
              setState(() => _isProcessing = true);

              try {
                await _dbService.rejectFundi(
                  widget.fundi.uid,
                  reason: _reasonController.text.trim(),
                );

                if (mounted) {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text("Application Rejected.")),
                  );
                }
              } catch (e) {
                if (mounted) {
                  setState(() => _isProcessing = false);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text("Error rejecting artisan: $e")),
                  );
                }
              }
            },
            child: const Text("Confirm Reject"),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final fundi = widget.fundi;

    // Checks whether URLs are non-null and not empty
    final bool hasProfilePic =
        fundi.profilePicUrl != null && fundi.profilePicUrl!.isNotEmpty;
    final bool hasNationalId =
        fundi.nationalIdUrl != null && fundi.nationalIdUrl!.isNotEmpty;

    return Scaffold(
      backgroundColor: const Color(0xFF0E1110),
      appBar: AppBar(
        title: Text(
          "Review Artisan",
          style: GoogleFonts.plusJakartaSans(color: Colors.white),
        ),
        backgroundColor: const Color(0xFF181C1A),
      ),
      body: _isProcessing
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFF10B981)),
            )
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Profile Photo
                  Center(
                    child: CircleAvatar(
                      radius: 50,
                      backgroundImage: hasProfilePic
                          ? NetworkImage(fundi.profilePicUrl!)
                          : null,
                      child: !hasProfilePic
                          ? const Icon(Icons.person, size: 50)
                          : null,
                    ),
                  ),
                  const SizedBox(height: 16),
                  Center(
                    child: Text(
                      fundi.name,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),

                  _buildDetailTile("Phone Number", fundi.phoneNumber),
                  _buildDetailTile("Email Address", fundi.email),
                  _buildDetailTile(
                    "Experience",
                    "${fundi.experienceYears} Years",
                  ),
                  _buildDetailTile("Skills", fundi.skills.join(", ")),
                  _buildDetailTile(
                    "Bio",
                    fundi.bio.isNotEmpty ? fundi.bio : "No bio provided",
                  ),

                  const SizedBox(height: 20),
                  Text(
                    "National ID Document / Photo",
                    style: GoogleFonts.plusJakartaSans(
                      color: Colors.grey,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 8),

                  Container(
                    width: double.infinity,
                    height: 200,
                    decoration: BoxDecoration(
                      color: const Color(0xFF181C1A),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFF252E29)),
                    ),
                    child: hasNationalId
                        ? Image.network(fundi.nationalIdUrl!, fit: BoxFit.cover)
                        : const Center(
                            child: Text(
                              "No ID Image Uploaded",
                              style: TextStyle(color: Colors.grey),
                            ),
                          ),
                  ),

                  const SizedBox(height: 30),

                  Row(
                    children: [
                      Expanded(
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.red.shade900,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                          onPressed: _showRejectDialog,
                          child: const Text(
                            "Reject",
                            style: TextStyle(color: Colors.white),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF10B981),
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                          onPressed: _approve,
                          child: const Text(
                            "Approve",
                            style: TextStyle(color: Colors.white),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildDetailTile(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8.0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: GoogleFonts.plusJakartaSans(
              color: Colors.grey,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: GoogleFonts.plusJakartaSans(
              color: Colors.white,
              fontSize: 15,
            ),
          ),
        ],
      ),
    );
  }
}
