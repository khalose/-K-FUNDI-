import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:uuid/uuid.dart';
import 'package:geolocator/geolocator.dart';

import '../models/booking_model.dart';
import '../models/user_model.dart';
import '../services/database_service.dart';
import 'active_job_screen.dart';

class BookingFormScreen extends StatefulWidget {
  final String? initialService;

  const BookingFormScreen({super.key, this.initialService});

  @override
  State<BookingFormScreen> createState() => _BookingFormScreenState();
}

class _BookingFormScreenState extends State<BookingFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _descriptionController = TextEditingController();
  final _priceController = TextEditingController();
  final _locationController = TextEditingController();

  final DatabaseService _dbService = DatabaseService();

  late String _selectedService;
  bool _isLoading = false;
  bool _isFetchingLocation = false;

  // Stored GPS Coordinates
  double? _currentLatitude;
  double? _currentLongitude;

  final List<String> _services = const [
    'Electrical & Wiring',
    'Plumbing & Drainage',
    'Carpentry & Furniture',
    'Appliance Repair',
    'Cleaning Services',
    'Painting & Decor',
    'HVAC & AC Service',
    'Roofing & Leaks',
    'Masonry & Tiling',
    'Gardening & Lawn',
    'CCTV & Security',
    'Locksmith Services',
  ];

  DateTime _selectedDate = DateTime.now().add(const Duration(hours: 2));
  TimeOfDay _selectedTime = TimeOfDay.now();

  @override
  void initState() {
    super.initState();
    if (widget.initialService != null &&
        _services.contains(widget.initialService)) {
      _selectedService = widget.initialService!;
    } else {
      _selectedService = _services.first;
    }

    // FIX: Wait for frame build completion before triggering location & context calls
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _getCurrentLocation();
      }
    });
  }

  @override
  void dispose() {
    _descriptionController.dispose();
    _priceController.dispose();
    _locationController.dispose();
    super.dispose();
  }

  /// Request Location Permission & Get Device GPS Coordinates safely
  Future<void> _getCurrentLocation() async {
    if (!mounted) return;
    setState(() => _isFetchingLocation = true);

    try {
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _showLocationSnackBar("Location services are disabled on your phone.");
        if (mounted) setState(() => _isFetchingLocation = false);
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          _showLocationSnackBar("Location permissions were denied.");
          if (mounted) setState(() => _isFetchingLocation = false);
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        _showLocationSnackBar(
          "Location permissions are permanently denied in settings.",
        );
        if (mounted) setState(() => _isFetchingLocation = false);
        return;
      }

      Position position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );

      if (!mounted) return;
      setState(() {
        _currentLatitude = position.latitude;
        _currentLongitude = position.longitude;
      });

      _showLocationSnackBar("GPS location captured successfully!", isError: false);
    } catch (e) {
      _showLocationSnackBar("Failed to acquire GPS location: $e");
    } finally {
      if (mounted) setState(() => _isFetchingLocation = false);
    }
  }

  void _showLocationSnackBar(String message, {bool isError = true}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: GoogleFonts.plusJakartaSans()),
        backgroundColor: isError ? Colors.redAccent : const Color(0xFF10B981),
        duration: const Duration(seconds: 3),
      ),
    );
  }

  Future<void> _selectDate(BuildContext context) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 30)),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.dark(
              primary: Color(0xFF10B981),
              onPrimary: Colors.white,
              surface: Color(0xFF181C1A),
              onSurface: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null && mounted) {
      setState(() {
        _selectedDate = DateTime(
          picked.year,
          picked.month,
          picked.day,
          _selectedTime.hour,
          _selectedTime.minute,
        );
      });
    }
  }

  Future<void> _selectTime(BuildContext context) async {
    final TimeOfDay? picked = await showTimePicker(
      context: context,
      initialTime: _selectedTime,
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.dark(
              primary: Color(0xFF10B981),
              onPrimary: Colors.white,
              surface: Color(0xFF181C1A),
              onSurface: Colors.white,
            ),
          ),
          child: child!,
        );
      },
    );
    if (picked != null && mounted) {
      setState(() {
        _selectedTime = picked;
        _selectedDate = DateTime(
          _selectedDate.year,
          _selectedDate.month,
          _selectedDate.day,
          picked.hour,
          picked.minute,
        );
      });
    }
  }

  Future<void> _submitBooking() async {
    if (!_formKey.currentState!.validate()) return;

    final description = _descriptionController.text.trim();
    final locationText = _locationController.text.trim();
    final priceText = _priceController.text.trim();

    final price = double.tryParse(priceText);
    if (price == null || price <= 0) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a valid target budget (KES)'),
        ),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      final firebaseUser = FirebaseAuth.instance.currentUser;
      if (firebaseUser == null) throw Exception("User not logged in");

      final UserModel? client = await _dbService.getUserProfile(
        firebaseUser.uid,
      );
      if (client == null) {
        throw Exception("Client profile not found in database");
      }

      final formattedSchedule =
          "${_selectedDate.day}/${_selectedDate.month}/${_selectedDate.year} at ${_selectedTime.format(context)}";
      final fullDescription =
          "$description\n\nPreferred Schedule: $formattedSchedule";

      final bookingId = const Uuid().v4();

      final booking = BookingModel(
        id: bookingId,
        clientId: client.uid,
        clientName: client.name,
        clientPhone: client.phoneNumber,
        fundiId: null,
        fundiName: null,
        fundiPhone: null,
        fundiProfilePic: null,
        serviceType: _selectedService,
        description: fullDescription,
        price: price,
        status: 'pending',
        location: locationText,
        latitude: _currentLatitude,
        longitude: _currentLongitude,
        timestamp: DateTime.now(),
        acceptedAt: null,
        completedAt: null,
      );

      await _dbService.createBooking(booking);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Broadcasting request to nearby Fundis...',
            style: GoogleFonts.plusJakartaSans(),
          ),
          backgroundColor: const Color(0xFF10B981),
        ),
      );

      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (context) =>
              ActiveJobScreen(bookingId: bookingId, isFundi: false),
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed to create request: $e'),
          backgroundColor: Colors.redAccent,
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0E1110),
      appBar: AppBar(
        backgroundColor: const Color(0xFF181C1A),
        elevation: 0,
        title: Text(
          "Request a Service",
          style: GoogleFonts.plusJakartaSans(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 18,
          ),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Notice Box
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFF10B981).withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: const Color(0xFF10B981).withValues(alpha: 0.3),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.search_rounded, color: Color(0xFF10B981)),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        "Describe your task and set your budget. We will broadcast your request to available Fundis nearby.",
                        style: GoogleFonts.plusJakartaSans(
                          color: Colors.white,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Category & Description
              _buildSectionTitle("1. SERVICE & DETAILS"),
              const SizedBox(height: 10),

              DropdownButtonFormField<String>(
                value: _selectedService,
                dropdownColor: const Color(0xFF181C1A),
                style: GoogleFonts.plusJakartaSans(color: Colors.white),
                decoration: _inputDecoration(
                  "Service Category",
                  Icons.category_outlined,
                ),
                items: _services.map((service) {
                  return DropdownMenuItem(value: service, child: Text(service));
                }).toList(),
                onChanged: (value) {
                  if (value != null && mounted) {
                    setState(() => _selectedService = value);
                  }
                },
              ),

              const SizedBox(height: 14),

              TextFormField(
                controller: _descriptionController,
                maxLines: 4,
                style: GoogleFonts.plusJakartaSans(color: Colors.white),
                decoration: _inputDecoration(
                  "Job Description...",
                  Icons.description_outlined,
                ),
                validator: (val) => val == null || val.trim().isEmpty
                    ? "Please enter a description"
                    : null,
              ),

              const SizedBox(height: 24),

              // Preferred Schedule
              _buildSectionTitle("2. PREFERRED SCHEDULE"),
              const SizedBox(height: 10),

              Row(
                children: [
                  Expanded(
                    child: InkWell(
                      onTap: () => _selectDate(context),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 16,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF181C1A),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFF252E29)),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.calendar_today,
                              color: Color(0xFF10B981),
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              "${_selectedDate.day}/${_selectedDate.month}/${_selectedDate.year}",
                              style: GoogleFonts.plusJakartaSans(
                                color: Colors.white,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: InkWell(
                      onTap: () => _selectTime(context),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 16,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF181C1A),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFF252E29)),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.access_time,
                              color: Color(0xFF10B981),
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Text(
                              _selectedTime.format(context),
                              style: GoogleFonts.plusJakartaSans(
                                color: Colors.white,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 24),

              // Location & Price
              _buildSectionTitle("3. LOCATION & BUDGET"),
              const SizedBox(height: 10),

              TextFormField(
                controller: _locationController,
                style: GoogleFonts.plusJakartaSans(color: Colors.white),
                decoration: _inputDecoration(
                  "Location / Estate (e.g. Kilimani, Nairobi)",
                  Icons.location_on_outlined,
                  suffixIcon: IconButton(
                    icon: _isFetchingLocation
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Color(0xFF10B981),
                            ),
                          )
                        : Icon(
                            _currentLatitude != null
                                ? Icons.my_location
                                : Icons.location_searching,
                            color: _currentLatitude != null
                                ? const Color(0xFF10B981)
                                : Colors.grey,
                          ),
                    onPressed: _getCurrentLocation,
                    tooltip: "Get Current Location",
                  ),
                ),
                validator: (val) => val == null || val.trim().isEmpty
                    ? "Please enter your location"
                    : null,
              ),

              if (_currentLatitude != null && _currentLongitude != null) ...[
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.only(left: 4.0),
                  child: Text(
                    "GPS Captured: ${_currentLatitude!.toStringAsFixed(4)}, ${_currentLongitude!.toStringAsFixed(4)}",
                    style: GoogleFonts.plusJakartaSans(
                      color: const Color(0xFF10B981),
                      fontSize: 11,
                    ),
                  ),
                ),
              ],

              const SizedBox(height: 14),

              TextFormField(
                controller: _priceController,
                keyboardType: TextInputType.number,
                style: GoogleFonts.plusJakartaSans(color: Colors.white),
                decoration: _inputDecoration(
                  "Budget in KES (e.g. 2500)",
                  Icons.payments_outlined,
                ),
                validator: (val) {
                  if (val == null || val.trim().isEmpty) {
                    return "Please enter a target budget";
                  }
                  if (double.tryParse(val.trim()) == null) {
                    return "Enter a valid number";
                  }
                  return null;
                },
              ),

              const SizedBox(height: 32),

              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton.icon(
                  onPressed: _isLoading ? null : _submitBooking,
                  icon: _isLoading
                      ? const SizedBox.shrink()
                      : const Icon(Icons.search_rounded, size: 20),
                  label: _isLoading
                      ? const SizedBox(
                          height: 22,
                          width: 22,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : Text(
                          "SEARCH FOR AVAILABLE FUNDI",
                          style: GoogleFonts.plusJakartaSans(
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.5,
                          ),
                        ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF10B981),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: GoogleFonts.plusJakartaSans(
        color: const Color(0xFF8A958F),
        fontSize: 11,
        fontWeight: FontWeight.bold,
        letterSpacing: 0.8,
      ),
    );
  }

  InputDecoration _inputDecoration(
    String label,
    IconData icon, {
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      labelText: label,
      labelStyle: GoogleFonts.plusJakartaSans(
        color: const Color(0xFF8A958F),
        fontSize: 13,
      ),
      prefixIcon: Icon(icon, color: const Color(0xFF10B981), size: 20),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: const Color(0xFF181C1A),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFF252E29)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Color(0xFF10B981)),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Colors.redAccent),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: const BorderSide(color: Colors.redAccent),
      ),
    );
  }
}