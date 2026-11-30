import 'package:cloud_firestore/cloud_firestore.dart';

class BookingModel {
  final String id;

  final String clientId;
  final String clientName;
  final String clientPhone;

  final String? fundiId;
  final String? fundiName;
  final String? fundiPhone;
  final String? fundiProfilePic;

  final String serviceType;
  final String description;
  final double price;

  final String status;

  final String location;
  final double? latitude;
  final double? longitude;

  // Added fields for Fundi coordinates
  final double? fundiLatitude;
  final double? fundiLongitude;

  final DateTime timestamp;

  final DateTime? acceptedAt;
  final DateTime? completedAt;

  // --- Rating & Review Fields ---
  final double? fundiRating;
  final String? fundiReview;
  final bool isFundiRated;

  final double? clientRating;
  final String? clientReview;
  final bool isClientRated;

  BookingModel({
    required this.id,
    required this.clientId,
    this.clientName = '',
    this.clientPhone = '',
    this.fundiId,
    this.fundiName,
    this.fundiPhone,
    this.fundiProfilePic,
    required this.serviceType,
    required this.description,
    required this.price,
    required this.status,
    this.location = '',
    this.latitude,
    this.longitude,
    this.fundiLatitude,
    this.fundiLongitude,
    required this.timestamp,
    this.acceptedAt,
    this.completedAt,
    this.fundiRating,
    this.fundiReview,
    this.isFundiRated = false,
    this.clientRating,
    this.clientReview,
    this.isClientRated = false,
  });

  static DateTime? _parseDateTime(dynamic value) {
    if (value == null) return null;
    if (value is Timestamp) return value.toDate();
    if (value is int) return DateTime.fromMillisecondsSinceEpoch(value);
    if (value is String) return DateTime.tryParse(value);
    return null;
  }

  factory BookingModel.fromSnapshot(DocumentSnapshot doc) {
    final data = doc.data() as Map<String, dynamic>? ?? {};
    return BookingModel.fromMap(data, doc.id);
  }

  factory BookingModel.fromMap(Map<String, dynamic> map, String docId) {
    final legacyIsRated = map['isRated'] ?? false;
    final legacyRating = (map['rating'] as num?)?.toDouble();
    final legacyReview = map['review'];

    return BookingModel(
      id: docId,
      clientId: map['clientId'] ?? '',
      clientName: map['clientName'] ?? '',
      clientPhone: map['clientPhone'] ?? '',
      fundiId: map['fundiId'],
      fundiName: map['fundiName'],
      fundiPhone: map['fundiPhone'],
      fundiProfilePic: map['fundiProfilePic'],
      serviceType: map['serviceType'] ?? '',
      description: map['description'] ?? '',
      price: (map['price'] as num?)?.toDouble() ?? 0.0,
      status: map['status'] ?? 'pending',
      location: map['location'] ?? '',
      latitude: (map['latitude'] as num?)?.toDouble(),
      longitude: (map['longitude'] as num?)?.toDouble(),
      fundiLatitude: (map['fundiLatitude'] as num?)?.toDouble(),
      fundiLongitude: (map['fundiLongitude'] as num?)?.toDouble(),
      timestamp: _parseDateTime(map['timestamp']) ?? DateTime.now(),
      acceptedAt: _parseDateTime(map['acceptedAt']),
      completedAt: _parseDateTime(map['completedAt']),

      fundiRating: (map['fundiRating'] as num?)?.toDouble() ?? legacyRating,
      fundiReview: map['fundiReview'] ?? legacyReview,
      isFundiRated: map['isFundiRated'] ?? legacyIsRated,

      clientRating: (map['clientRating'] as num?)?.toDouble(),
      clientReview: map['clientReview'],
      isClientRated: map['isClientRated'] ?? false,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'clientId': clientId,
      'clientName': clientName,
      'clientPhone': clientPhone,
      'fundiId': fundiId,
      'fundiName': fundiName,
      'fundiPhone': fundiPhone,
      'fundiProfilePic': fundiProfilePic,
      'serviceType': serviceType,
      'description': description,
      'price': price,
      'status': status,
      'location': location,
      'latitude': latitude,
      'longitude': longitude,
      'fundiLatitude': fundiLatitude,
      'fundiLongitude': fundiLongitude,
      'timestamp': Timestamp.fromDate(timestamp),
      'acceptedAt': acceptedAt != null ? Timestamp.fromDate(acceptedAt!) : null,
      'completedAt': completedAt != null
          ? Timestamp.fromDate(completedAt!)
          : null,

      'fundiRating': fundiRating,
      'fundiReview': fundiReview,
      'isFundiRated': isFundiRated,
      'clientRating': clientRating,
      'clientReview': clientReview,
      'isClientRated': isClientRated,

      'rating': fundiRating,
      'review': fundiReview,
      'isRated': isFundiRated,
    };
  }

  BookingModel copyWith({
    String? id,
    String? clientId,
    String? clientName,
    String? clientPhone,
    String? fundiId,
    String? fundiName,
    String? fundiPhone,
    String? fundiProfilePic,
    String? serviceType,
    String? description,
    double? price,
    String? status,
    String? location,
    double? latitude,
    double? longitude,
    double? fundiLatitude,
    double? fundiLongitude,
    DateTime? timestamp,
    DateTime? acceptedAt,
    DateTime? completedAt,
    double? fundiRating,
    String? fundiReview,
    bool? isFundiRated,
    double? clientRating,
    String? clientReview,
    bool? isClientRated,
  }) {
    return BookingModel(
      id: id ?? this.id,
      clientId: clientId ?? this.clientId,
      clientName: clientName ?? this.clientName,
      clientPhone: clientPhone ?? this.clientPhone,
      fundiId: fundiId ?? this.fundiId,
      fundiName: fundiName ?? this.fundiName,
      fundiPhone: fundiPhone ?? this.fundiPhone,
      fundiProfilePic: fundiProfilePic ?? this.fundiProfilePic,
      serviceType: serviceType ?? this.serviceType,
      description: description ?? this.description,
      price: price ?? this.price,
      status: status ?? this.status,
      location: location ?? this.location,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      fundiLatitude: fundiLatitude ?? this.fundiLatitude,
      fundiLongitude: fundiLongitude ?? this.fundiLongitude,
      timestamp: timestamp ?? this.timestamp,
      acceptedAt: acceptedAt ?? this.acceptedAt,
      completedAt: completedAt ?? this.completedAt,
      fundiRating: fundiRating ?? this.fundiRating,
      fundiReview: fundiReview ?? this.fundiReview,
      isFundiRated: isFundiRated ?? this.isFundiRated,
      clientRating: clientRating ?? this.clientRating,
      clientReview: clientReview ?? this.clientReview,
      isClientRated: isClientRated ?? this.isClientRated,
    );
  }
}