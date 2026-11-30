import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import '../models/booking_model.dart';
import '../models/user_model.dart';
import '../services/database_service.dart';

class ChatScreen extends StatefulWidget {
  final String bookingId;
  const ChatScreen({super.key, required this.bookingId});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final _messageController = TextEditingController();
  final _dbService = DatabaseService();
  final _currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';

  String _partnerName = "Loading details...";
  String? _resolvedPartnerId;

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  /// Safely resolves partner details outside the build loop
  Future<void> _resolvePartnerName(BookingModel booking) async {
    final bool isMeClient = booking.clientId == _currentUserId;
    final String targetUid = isMeClient
        ? (booking.fundiId ?? '')
        : booking.clientId;

    // Prevent duplicate network calls for the same target user
    if (targetUid == _resolvedPartnerId) return;
    _resolvedPartnerId = targetUid;

    if (targetUid.isEmpty) {
      if (mounted) {
        setState(() => _partnerName = "Waiting for match...");
      }
      return;
    }

    try {
      UserModel? partner = await _dbService.getUserProfile(targetUid);
      if (mounted) {
        setState(() {
          _partnerName = partner?.name ?? "Verified User";
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() => _partnerName = "Verified User");
      }
    }
  }

  void _sendMessage() {
    final text = _messageController.text.trim();
    if (text.isNotEmpty) {
      _dbService.sendChatMessage(widget.bookingId, _currentUserId, text);
      _messageController.clear();
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<BookingModel>(
      stream: _dbService.getBookingStream(widget.bookingId),
      builder: (context, bookingSnapshot) {
        if (bookingSnapshot.hasError) {
          return Scaffold(
            backgroundColor: const Color(0xFF121413),
            appBar: AppBar(
              backgroundColor: const Color(0xFF1E2220),
              title: const Text("Error Loading Chat"),
            ),
            body: Center(
              child: Text(
                "Unable to load chat: ${bookingSnapshot.error}",
                style: const TextStyle(color: Colors.redAccent),
              ),
            ),
          );
        }

        // Trigger resolution side-effect cleanly without breaking state management
        if (bookingSnapshot.hasData) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _resolvePartnerName(bookingSnapshot.data!);
          });
        }

        return Scaffold(
          backgroundColor: const Color(0xFF121413),
          appBar: AppBar(
            backgroundColor: const Color(0xFF1E2220),
            elevation: 0,
            iconTheme: const IconThemeData(color: Colors.white),
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  "Secure Messaging Channel",
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                    color: Colors.white,
                  ),
                ),
                Text(
                  "Chatting with: $_partnerName",
                  style: const TextStyle(
                    fontSize: 12,
                    color: Colors.amber,
                    fontWeight: FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
          body: Column(
            children: [
              Expanded(
                child: StreamBuilder<QuerySnapshot>(
                  stream: _dbService.streamChatMessages(widget.bookingId),
                  builder: (context, snapshot) {
                    if (snapshot.connectionState == ConnectionState.waiting) {
                      return const Center(
                        child: CircularProgressIndicator(color: Colors.green),
                      );
                    }

                    if (snapshot.hasError) {
                      return const Center(
                        child: Text(
                          "Failed to load messages",
                          style: TextStyle(color: Colors.redAccent),
                        ),
                      );
                    }

                    if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24.0),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.chat_bubble_outline,
                                color: Color(0xFF2C3531),
                                size: 44,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                "No messages yet. Send a message to coordinate with $_partnerName.",
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Color(0xFF8A958F),
                                  fontSize: 14,
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    }

                    final docs = snapshot.data!.docs;

                    return ListView.builder(
                      reverse: true,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 12,
                      ),
                      itemCount: docs.length,
                      itemBuilder: (context, index) {
                        final rawData = docs[index].data();
                        if (rawData == null) return const SizedBox.shrink();

                        final data = rawData as Map<String, dynamic>;
                        final bool isMe = data['senderId'] == _currentUserId;

                        return Align(
                          alignment: isMe
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child: Container(
                            margin: const EdgeInsets.symmetric(vertical: 4),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: isMe
                                  ? const Color(0xFF0A3C26)
                                  : const Color(0xFF2C3531),
                              borderRadius: BorderRadius.only(
                                topLeft: const Radius.circular(12),
                                topRight: const Radius.circular(12),
                                bottomLeft: isMe
                                    ? const Radius.circular(12)
                                    : Radius.zero,
                                bottomRight: isMe
                                    ? Radius.zero
                                    : const Radius.circular(12),
                              ),
                            ),
                            child: Text(
                              data['text'] ?? '',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                              ),
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
              Container(
                padding: const EdgeInsets.all(16),
                color: const Color(0xFF1E2220),
                child: SafeArea(
                  top: false,
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _messageController,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: InputDecoration(
                            hintText: "Type a message or arrival details...",
                            hintStyle: const TextStyle(
                              color: Color(0xFF8A958F),
                              fontSize: 14,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(24),
                              borderSide: BorderSide.none,
                            ),
                            fillColor: const Color(0xFF2C3531),
                            filled: true,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 10,
                            ),
                          ),
                          style: const TextStyle(color: Colors.white),
                        ),
                      ),
                      const SizedBox(width: 8),
                      CircleAvatar(
                        backgroundColor: Colors.green,
                        radius: 22,
                        child: IconButton(
                          icon: const Icon(
                            Icons.send,
                            color: Colors.white,
                            size: 18,
                          ),
                          onPressed: _sendMessage,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
