import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../services/database_service.dart';
import '../models/booking_model.dart';

class ActiveJobScreen extends StatefulWidget {
  final String bookingId;
  final bool isFundi;

  const ActiveJobScreen({
    super.key,
    required this.bookingId,
    required this.isFundi,
  });

  @override
  State<ActiveJobScreen> createState() => _ActiveJobScreenState();
}

class _ActiveJobScreenState extends State<ActiveJobScreen> {
  final _dbService = DatabaseService();
  final _messageController = TextEditingController();
  final _auth = FirebaseAuth.instance;
  final MapController _mapController = MapController();

  // Default fallback to Nairobi coordinates if booking coordinates aren't set yet
  static final LatLng _defaultLocation = const LatLng(-1.286389, 36.817223);

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  String _getPartnerName(BookingModel booking) {
    if (widget.isFundi) {
      return booking.clientName;
    }
    return booking.fundiName ?? "Seeking local Fundi...";
  }

  Future<void> _sendMessage() async {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;

    final user = _auth.currentUser;
    if (user == null) return;

    _messageController.clear();

    try {
      await _dbService.sendChatMessage(widget.bookingId, user.uid, text);
    } catch (e) {
      _messageController.text = text;
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("Failed to send message: $e"),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF121413),
      body: StreamBuilder<BookingModel>(
        stream: _dbService.getBookingStream(widget.bookingId),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: CircularProgressIndicator(color: Colors.green),
            );
          }

          if (snapshot.hasError || !snapshot.hasData) {
            return const Center(
              child: Text(
                "Error loading job details.",
                style: TextStyle(color: Colors.redAccent),
              ),
            );
          }

          final booking = snapshot.data!;
          final bool isJobAccepted =
              booking.status == 'accepted' || booking.status == 'completed';

          final LatLng clientLoc = _defaultLocation;
          final LatLng? fundiLoc = isJobAccepted ? _defaultLocation : null;

          return Stack(
            children: [
              // 1. BACKGROUND MAP LAYER
              FlutterMap(
                mapController: _mapController,
                options: MapOptions(
                  initialCenter: clientLoc,
                  initialZoom: 15.0,
                ),
                children: [
                  TileLayer(
                    urlTemplate:
                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.example.fundiapp',
                  ),
                  MarkerLayer(
                    markers: [
                      // Client Marker
                      Marker(
                        point: clientLoc,
                        width: 40,
                        height: 40,
                        child: const Icon(
                          Icons.location_pin,
                          color: Colors.green,
                          size: 40,
                        ),
                      ),
                      // Fundi Marker (If accepted/assigned)
                      if (fundiLoc != null)
                        Marker(
                          point: fundiLoc,
                          width: 40,
                          height: 40,
                          child: const Icon(
                            Icons.engineering,
                            color: Colors.amber,
                            size: 40,
                          ),
                        ),
                    ],
                  ),
                ],
              ),

              // 2. FLOATING BACK BUTTON
              Positioned(
                top: MediaQuery.of(context).padding.top + 8,
                left: 16,
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E2220).withOpacity(0.95),
                    shape: BoxShape.circle,
                    border: Border.all(color: const Color(0xFF2C3531)),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.3),
                        blurRadius: 8,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                  child: IconButton(
                    icon: const Icon(
                      Icons.arrow_back,
                      color: Colors.white,
                      size: 20,
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                    tooltip: "Back",
                  ),
                ),
              ),

              // 3. TOP STATUS OVERLAY HEADER (Pushed right to avoid covering the back button)
              Positioned(
                top: MediaQuery.of(context).padding.top + 8,
                left: 72,
                right: 16,
                child: _buildJobStatusHeader(booking),
              ),

              // 4. SLIDING BOTTOM SHEET (Details + Chat)
              DraggableScrollableSheet(
                initialChildSize: 0.42,
                minChildSize: 0.25,
                maxChildSize: 0.85,
                builder: (context, scrollController) {
                  return Container(
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E2220),
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(20),
                      ),
                      border: Border.all(color: const Color(0xFF2C3531)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.4),
                          blurRadius: 10,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: ListView(
                      controller: scrollController,
                      padding: const EdgeInsets.all(16),
                      children: [
                        // Drag Handle Pill
                        Center(
                          child: Container(
                            width: 36,
                            height: 4,
                            margin: const EdgeInsets.only(bottom: 12),
                            decoration: BoxDecoration(
                              color: const Color(0xFF2C3531),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        ),

                        // Job Summary Card
                        _buildJobDetailsCard(booking),
                        const SizedBox(height: 12),

                        // State UI: Waiting vs Connected Chat
                        if (!isJobAccepted)
                          _buildWaitingStateUI()
                        else ...[
                          const Text(
                            "SECURE CHANNEL",
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF8A958F),
                              letterSpacing: 0.5,
                            ),
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            height: 250,
                            child: _buildChatInterfaceUI(booking),
                          ),
                        ],
                      ],
                    ),
                  );
                },
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildJobStatusHeader(BookingModel booking) {
    final bool isPending = booking.status == 'pending';
    final bool isAccepted = booking.status == 'accepted';
    final bool isCompleted = booking.status == 'completed';

    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
      decoration: BoxDecoration(
        color: const Color(0xFF1E2220).withOpacity(0.95),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFF2C3531)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          _buildStatusStep("Requested", true, isPending),
          _buildStatusLine(isAccepted || isCompleted),
          _buildStatusStep(
            "In Progress",
            isAccepted || isCompleted,
            isAccepted,
          ),
          _buildStatusLine(isCompleted),
          _buildStatusStep("Done", isCompleted, isCompleted),
        ],
      ),
    );
  }

  Widget _buildStatusStep(String title, bool isAchieved, bool isActive) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        CircleAvatar(
          radius: 10,
          backgroundColor: isActive
              ? Colors.green
              : (isAchieved
                    ? const Color(0xFF0A3C26)
                    : const Color(0xFF2C3531)),
          child: Icon(
            isAchieved ? Icons.check : Icons.radio_button_unchecked,
            size: 10,
            color: isActive || isAchieved ? Colors.white : Colors.grey,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          title,
          style: TextStyle(
            fontSize: 10,
            fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
            color: isActive
                ? Colors.green
                : (isAchieved ? Colors.white70 : Colors.grey),
          ),
        ),
      ],
    );
  }

  Widget _buildStatusLine(bool passed) {
    return Expanded(
      child: Container(
        height: 2,
        margin: const EdgeInsets.symmetric(horizontal: 4),
        color: passed ? Colors.green : const Color(0xFF2C3531),
      ),
    );
  }

  Widget _buildJobDetailsCard(BookingModel booking) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFF121413),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFF2C3531)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                booking.serviceType.toUpperCase(),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
              Text(
                "KES ${booking.price.toStringAsFixed(0)}",
                style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 15,
                  color: Colors.green,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            booking.description,
            style: const TextStyle(color: Color(0xFFE4E8E5), fontSize: 12),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(Icons.person, color: Colors.amber, size: 14),
              const SizedBox(width: 6),
              Text(
                widget.isFundi
                    ? "Client: ${booking.clientName}"
                    : "Fundi: ${_getPartnerName(booking)}",
                style: const TextStyle(color: Colors.amber, fontSize: 12),
              ),
            ],
          ),
          if (widget.isFundi && booking.status == 'accepted') ...[
            const SizedBox(height: 10),
            ElevatedButton.icon(
              onPressed: () async {
                await _dbService.updateBookingStatus(
                  widget.bookingId,
                  'completed',
                );
              },
              icon: const Icon(Icons.check_circle, size: 16),
              label: const Text("Complete Work"),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(36),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildWaitingStateUI() {
    return const Padding(
      padding: EdgeInsets.symmetric(vertical: 20.0),
      child: Column(
        children: [
          Icon(Icons.radar, size: 40, color: Colors.amber),
          SizedBox(height: 10),
          Text(
            "Searching for nearby Fundis...",
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.bold,
              color: Colors.white,
            ),
          ),
          SizedBox(height: 4),
          Text(
            "Your map radar is active. We're alerting Fundis in your area.",
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFF8A958F), fontSize: 12),
          ),
        ],
      ),
    );
  }

  Widget _buildChatInterfaceUI(BookingModel booking) {
    final currentUser = _auth.currentUser;

    return Column(
      children: [
        Expanded(
          child: StreamBuilder<QuerySnapshot>(
            stream: _dbService.streamChatMessages(widget.bookingId),
            builder: (context, snapshot) {
              if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                return const Center(
                  child: Text(
                    "No messages yet. Say hello!",
                    style: TextStyle(color: Color(0xFF8A958F), fontSize: 12),
                  ),
                );
              }

              final docs = snapshot.data!.docs;
              return ListView.builder(
                reverse: true,
                itemCount: docs.length,
                itemBuilder: (context, index) {
                  final data = docs[index].data() as Map<String, dynamic>?;
                  if (data == null) return const SizedBox();

                  final senderId = data['senderId'] ?? '';
                  final text = data['text'] ?? '';
                  final isMe = senderId == currentUser?.uid;

                  return Align(
                    alignment: isMe
                        ? Alignment.centerRight
                        : Alignment.centerLeft,
                    child: Container(
                      margin: const EdgeInsets.symmetric(vertical: 3),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: isMe
                            ? const Color(0xFF0A3C26)
                            : const Color(0xFF2C3531),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        text,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _messageController,
                onSubmitted: (_) => _sendMessage(),
                decoration: InputDecoration(
                  hintText: "Type a message...",
                  hintStyle: const TextStyle(
                    color: Color(0xFF8A958F),
                    fontSize: 13,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(20),
                    borderSide: BorderSide.none,
                  ),
                  fillColor: const Color(0xFF121413),
                  filled: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 8,
                  ),
                ),
                style: const TextStyle(color: Colors.white, fontSize: 13),
              ),
            ),
            const SizedBox(width: 6),
            CircleAvatar(
              backgroundColor: Colors.green,
              radius: 18,
              child: IconButton(
                icon: const Icon(Icons.send, color: Colors.white, size: 14),
                onPressed: _sendMessage,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
