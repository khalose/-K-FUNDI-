import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../services/database_service.dart';

class RatingDialog extends StatefulWidget {
  final String bookingId;
  final String fundiId;
  final String fundiName;

  const RatingDialog({
    super.key,
    required this.bookingId,
    required this.fundiId,
    required this.fundiName,
  });

  @override
  State<RatingDialog> createState() => _RatingDialogState();
}

class _RatingDialogState extends State<RatingDialog> {
  final DatabaseService _dbService = DatabaseService();
  final TextEditingController _reviewController = TextEditingController();

  // Force initial rating to 0.0 (Unselected)
  double _rating = 0.0;
  bool _isSubmitting = false;
  bool _isSuccess = false;

  @override
  void initState() {
    super.initState();
    _rating = 0.0; // Ensures fresh initialization
  }

  @override
  void dispose() {
    _reviewController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_rating <= 0.0) return;

    setState(() => _isSubmitting = true);

    try {
      await _dbService.submitRating(
        bookingId: widget.bookingId,
        fundiId: widget.fundiId,
        rating: _rating,
        review: _reviewController.text.trim(),
      );

      if (!mounted) return;

      // Show inline success screen inside dialog
      setState(() {
        _isSubmitting = false;
        _isSuccess = true;
      });

      // Wait 1.5 seconds so user sees the "Thank You" message, then close
      await Future.delayed(const Duration(milliseconds: 1500));

      if (mounted) {
        Navigator.of(context).pop(true); // Close dialog with success signal
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSubmitting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              "Error submitting rating: $e",
              style: GoogleFonts.plusJakartaSans(),
            ),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: const Color(0xFF181C1A),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(24.0),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          child: _isSuccess
              ? Column(
                  key: const ValueKey("success_view"),
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.check_circle_rounded,
                      color: Color(0xFF10B981),
                      size: 60,
                    ),
                    const SizedBox(height: 16),
                    Text(
                      "Thank You!",
                      style: GoogleFonts.plusJakartaSans(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      "Your feedback helps improve our community.",
                      textAlign: TextAlign.center,
                      style: GoogleFonts.plusJakartaSans(
                        color: const Color(0xFF8A958F),
                        fontSize: 13,
                      ),
                    ),
                  ],
                )
              : Column(
                  key: const ValueKey("form_view"),
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      "Rate ${widget.fundiName}",
                      style: GoogleFonts.plusJakartaSans(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      "How was your experience with this artisan?",
                      textAlign: TextAlign.center,
                      style: GoogleFonts.plusJakartaSans(
                        color: const Color(0xFF8A958F),
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 20),

                    // 5-Star Selector
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(5, (index) {
                        final starNumber = (index + 1).toDouble();
                        final isFilled = starNumber <= _rating;

                        return IconButton(
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          constraints: const BoxConstraints(),
                          icon: Icon(
                            isFilled
                                ? Icons.star_rounded
                                : Icons.star_outline_rounded,
                            color: isFilled
                                ? Colors.amber
                                : const Color(0xFF4A5568),
                            size: 36,
                          ),
                          onPressed: () {
                            setState(() => _rating = starNumber);
                          },
                        );
                      }),
                    ),

                    if (_rating > 0) ...[
                      const SizedBox(height: 8),
                      Text(
                        "${_rating.toInt()} / 5 Stars Selected",
                        style: GoogleFonts.plusJakartaSans(
                          color: Colors.amber,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],

                    const SizedBox(height: 16),

                    // Optional Review Text Field
                    TextField(
                      controller: _reviewController,
                      style: GoogleFonts.plusJakartaSans(color: Colors.white),
                      maxLines: 3,
                      decoration: InputDecoration(
                        hintText: "Write a short review (optional)...",
                        hintStyle: GoogleFonts.plusJakartaSans(
                          color: const Color(0xFF64748B),
                          fontSize: 13,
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

                    // Buttons
                    _isSubmitting
                        ? const CircularProgressIndicator(
                            color: Color(0xFF10B981),
                          )
                        : Row(
                            children: [
                              Expanded(
                                child: TextButton(
                                  onPressed: () => Navigator.pop(context),
                                  child: Text(
                                    "Later",
                                    style: GoogleFonts.plusJakartaSans(
                                      color: const Color(0xFF8A958F),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: ElevatedButton(
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF10B981),
                                    foregroundColor: Colors.white,
                                    disabledBackgroundColor: const Color(
                                      0xFF10B981,
                                    ).withValues(alpha: 0.3),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  onPressed: _rating > 0 ? _submit : null,
                                  child: Text(
                                    "Submit",
                                    style: GoogleFonts.plusJakartaSans(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                  ],
                ),
        ),
      ),
    );
  }
}
