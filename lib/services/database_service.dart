import 'dart:io';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';

import '../models/booking_model.dart';
import '../models/user_model.dart';

class DatabaseService {
  final FirebaseFirestore _db = FirebaseFirestore.instance;
  final FirebaseStorage _storage = FirebaseStorage.instance;

  // =====================================================
  // USER METHODS
  // =====================================================

  Future<void> createUserProfile(UserModel user) async {
    await _db.collection('users').doc(user.uid).set(user.toMap());
  }

  Future<UserModel?> getUserProfile(String uid) async {
    try {
      final doc = await _db.collection('users').doc(uid).get();

      if (!doc.exists || doc.data() == null) {
        return null;
      }

      return UserModel.fromMap(doc.data()!);
    } catch (e) {
      print("getUserProfile error: $e");
      return null;
    }
  }

  Future<bool> userProfileExists(String uid) async {
    try {
      final doc = await _db.collection('users').doc(uid).get();
      return doc.exists;
    } catch (_) {
      return false;
    }
  }

  Future<void> updateUserProfile(String uid, Map<String, dynamic> data) async {
    await _db.collection('users').doc(uid).update(data);
  }

  // =====================================================
  // FUNDI APPROVAL
  // =====================================================

  Stream<List<UserModel>> getPendingFundis() {
    return _db
        .collection('users')
        .where('role', isEqualTo: 'fundi')
        .where('isApproved', isEqualTo: false)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => UserModel.fromMap(doc.data()))
              .toList(),
        );
  }

  Future<void> approveFundi(String uid) async {
    await _db.collection('users').doc(uid).update({
      'isApproved': true,
      'isRejected': false,
      'rejectionReason': null,
    });
  }

  /// Rejects a fundi application with an optional rejection reason.
  /// Fully backward-compatible: calling `rejectFundi(uid)` still works!
  Future<void> rejectFundi(String uid, {String? reason}) async {
    final Map<String, dynamic> updateData = {
      'isApproved': false,
      'isRejected': true,
    };

    if (reason != null && reason.trim().isNotEmpty) {
      updateData['rejectionReason'] = reason.trim();
    }

    await _db.collection('users').doc(uid).update(updateData);
  }

  // =====================================================
  // BOOKINGS
  // =====================================================

  Future<void> createBooking(BookingModel booking) async {
    await _db.collection('bookings').doc(booking.id).set(booking.toMap());
  }

  Future<void> cancelBooking(String bookingId) async {
    await _db.collection('bookings').doc(bookingId).update({
      'status': 'cancelled',
      'cancelledAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> completeBooking(String bookingId) async {
    await _db.collection('bookings').doc(bookingId).update({
      'status': 'completed',
      'completedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> updateBookingStatus(String bookingId, String status) async {
    await _db.collection('bookings').doc(bookingId).update({'status': status});
  }

  // =====================================================
  // ACCEPT JOB
  // =====================================================

  /// Overloaded helper method matching (bookingId, fundiId) signature
  Future<void> acceptBooking(String bookingId, String fundiId) async {
    final docRef = _db.collection('bookings').doc(bookingId);

    await _db.runTransaction((transaction) async {
      final snapshot = await transaction.get(docRef);

      if (!snapshot.exists) {
        throw Exception('This job request no longer exists.');
      }

      final currentStatus = snapshot.data()?['status'];

      if (currentStatus != 'pending') {
        throw Exception('This job has already been accepted by another fundi.');
      }

      // Fetch fundi user profile from users collection
      final fundiDoc = await transaction.get(
        _db.collection('users').doc(fundiId),
      );
      final fundiData = fundiDoc.data();

      // Fallback check: Extract name and phone robustly
      final fundiName = fundiData?['name'] ?? fundiData?['fullName'] ?? 'Fundi';
      final fundiPhone = fundiData?['phoneNumber'] ?? fundiData?['phone'] ?? '';
      final fundiPic =
          fundiData?['profilePicUrl'] ?? fundiData?['avatarUrl'] ?? '';

      transaction.update(docRef, {
        'status': 'accepted',
        'fundiId': fundiId,
        'fundiName': fundiName,
        'fundiPhone': fundiPhone,
        'fundiProfilePic': fundiPic,
        'acceptedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  Future<void> acceptJob({
    required BookingModel booking,
    required UserModel fundi,
  }) async {
    final docRef = _db.collection('bookings').doc(booking.id);

    await _db.runTransaction((transaction) async {
      final snapshot = await transaction.get(docRef);

      if (!snapshot.exists) {
        throw Exception('This job request no longer exists.');
      }

      final currentStatus = snapshot.data()?['status'];

      if (currentStatus != 'pending') {
        throw Exception('This job has already been accepted by another fundi.');
      }

      transaction.update(docRef, {
        'status': 'accepted',
        'fundiId': fundi.uid,
        'fundiName': fundi.name,
        'fundiPhone': fundi.phoneNumber,
        'fundiProfilePic': fundi.profilePicUrl,
        'acceptedAt': FieldValue.serverTimestamp(),
      });
    });
  }

  // =====================================================
  // STORAGE
  // =====================================================

  /// Uploads an image file to Firebase Storage and returns its public URL
  Future<String?> uploadImage({
    required String uid,
    required File file,
    required String folder, // e.g. 'profile_photos' or 'national_ids'
  }) async {
    try {
      Reference ref = _storage.ref().child(folder).child('$uid.jpg');
      UploadTask uploadTask = ref.putFile(file);
      TaskSnapshot snapshot = await uploadTask;
      return await snapshot.ref.getDownloadURL();
    } catch (e) {
      print("Error uploading image: $e");
      return null;
    }
  }

  // =====================================================
  // STREAMS & FILTERING
  // =====================================================

  /// Streams raw QuerySnapshot for pending bookings used by standard StreamBuilder widgets
  Stream<QuerySnapshot> streamPendingBookings() {
    return _db
        .collection('bookings')
        .where('status', isEqualTo: 'pending')
        .snapshots();
  }

  /// Streams all client bookings regardless of status
  Stream<List<BookingModel>> getClientBookings(String clientId) {
    return _db
        .collection('bookings')
        .where('clientId', isEqualTo: clientId)
        .snapshots()
        .map((snapshot) {
          final list = snapshot.docs
              .map((doc) => BookingModel.fromMap(doc.data(), doc.id))
              .toList();

          list.sort((a, b) => b.timestamp.compareTo(a.timestamp));
          return list;
        });
  }

  /// Active bookings filter used on home screen
  Stream<List<BookingModel>> getActiveClientBookings(String clientId) {
    return _db
        .collection('bookings')
        .where('clientId', isEqualTo: clientId)
        .where('status', whereIn: ['pending', 'accepted', 'in_progress'])
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => BookingModel.fromMap(doc.data(), doc.id))
              .toList(),
        );
  }

  /// Stream active bookings matching method signature in legacy callers
  Stream<List<BookingModel>> getClientActiveBookings(String clientId) {
    return getActiveClientBookings(clientId);
  }

  /// Completed bookings for history tracking
  Stream<List<BookingModel>> getCompletedClientBookings(String clientId) {
    return _db
        .collection('bookings')
        .where('clientId', isEqualTo: clientId)
        .where('status', isEqualTo: 'completed')
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => BookingModel.fromMap(doc.data(), doc.id))
              .toList(),
        );
  }

  /// Detects completed bookings that have not yet been rated by the client
  Stream<List<BookingModel>> getUnratedCompletedBookings(String clientId) {
    return _db
        .collection('bookings')
        .where('clientId', isEqualTo: clientId)
        .where('status', isEqualTo: 'completed')
        .where('isRated', isEqualTo: false)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => BookingModel.fromMap(doc.data(), doc.id))
              .toList(),
        );
  }

  Stream<List<BookingModel>> getFundiActiveJobs(String fundiId) {
    return _db
        .collection('bookings')
        .where('fundiId', isEqualTo: fundiId)
        .where('status', whereIn: ['accepted', 'in_progress'])
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => BookingModel.fromMap(doc.data(), doc.id))
              .toList(),
        );
  }

  // =====================================================
  // AVAILABLE JOBS
  // =====================================================

  Stream<List<BookingModel>> getAvailableJobsForFundi(
    List<String> fundiSkills,
  ) {
    if (fundiSkills.isEmpty) {
      return Stream.value([]);
    }

    final querySkills = fundiSkills.length > 10
        ? fundiSkills.sublist(0, 10)
        : fundiSkills;

    return _db
        .collection('bookings')
        .where('status', isEqualTo: 'pending')
        .where('serviceType', whereIn: querySkills)
        .snapshots()
        .map(
          (snapshot) => snapshot.docs
              .map((doc) => BookingModel.fromMap(doc.data(), doc.id))
              .toList(),
        );
  }

  // =====================================================
  // SINGLE BOOKING
  // =====================================================

  Stream<BookingModel> getBookingStream(String bookingId) {
    return _db.collection('bookings').doc(bookingId).snapshots().map((
      snapshot,
    ) {
      if (!snapshot.exists || snapshot.data() == null) {
        throw Exception('Booking not found');
      }

      return BookingModel.fromMap(snapshot.data()!, snapshot.id);
    });
  }

  Stream<DocumentSnapshot<Map<String, dynamic>>> streamBooking(
    String bookingId,
  ) {
    return _db.collection('bookings').doc(bookingId).snapshots();
  }

  // =====================================================
  // CHAT
  // =====================================================

  Future<void> sendChatMessage(
    String bookingId,
    String senderId,
    String text,
  ) async {
    if (text.trim().isEmpty) return;

    await _db.collection('bookings').doc(bookingId).collection('messages').add({
      'senderId': senderId,
      'text': text.trim(),
      'timestamp': FieldValue.serverTimestamp(),
    });
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> streamChatMessages(
    String bookingId,
  ) {
    return _db
        .collection('bookings')
        .doc(bookingId)
        .collection('messages')
        .orderBy('timestamp', descending: true)
        .snapshots();
  }

  // =====================================================
  // RATINGS & REVIEWS
  // =====================================================

  /// Transactional submission for booking-level ratings and running average updates
  Future<void> submitRating({
    required String bookingId,
    required String fundiId,
    required double rating,
    required String review,
  }) async {
    final bookingRef = _db.collection('bookings').doc(bookingId);
    final fundiRef = _db.collection('users').doc(fundiId);

    await _db.runTransaction((transaction) async {
      final fundiDoc = await transaction.get(fundiRef);

      // Update the booking document with rating details
      transaction.update(bookingRef, {
        'rating': rating,
        'review': review,
        'isRated': true,
      });

      // Recalculate and update the Fundi's profile rating
      if (fundiDoc.exists) {
        final data = fundiDoc.data() ?? {};
        final double currentRating = (data['rating'] ?? 5.0).toDouble();
        final int totalRatings = (data['totalRatings'] ?? 0);
        final int newTotalRatings = totalRatings + 1;
        final double updatedRating =
            ((currentRating * totalRatings) + rating) / newTotalRatings;

        transaction.update(fundiRef, {
          'rating': double.parse(updatedRating.toStringAsFixed(2)),
          'totalRatings': newTotalRatings,
        });
      }
    });
  }

  /// Legacy helper method maintaining backward compatibility
  Future<void> rateFundi({
    required String fundiId,
    required double rating,
  }) async {
    final docRef = _db.collection('users').doc(fundiId);

    await _db.runTransaction((transaction) async {
      final doc = await transaction.get(docRef);

      if (!doc.exists) return;

      final data = doc.data()!;
      final double currentRating = (data['rating'] ?? 5.0).toDouble();
      final int totalRatings = (data['totalRatings'] ?? 0);
      final int newTotalRatings = totalRatings + 1;
      final double updatedRating =
          ((currentRating * totalRatings) + rating) / newTotalRatings;

      transaction.update(docRef, {
        'rating': double.parse(updatedRating.toStringAsFixed(2)),
        'totalRatings': newTotalRatings,
      });
    });
  }
}
