import 'package:cloud_firestore/cloud_firestore.dart';

class UserModel {
  final String uid;
  final String phoneNumber;
  final String email;
  final String name;
  final String role; // client | fundi | admin
  final String profilePicUrl;
  final DateTime createdAt;
  final bool isOnboarded;


  final bool isApproved;
  final bool isRejected;
  final String? rejectionReason;


  final String idNumber;
  final String nationalIdImageUrl;

  String? get nationalIdUrl =>
      nationalIdImageUrl.isNotEmpty ? nationalIdImageUrl : null;

  // ==========================
  // FUNDI DETAILS
  // ==========================
  final List<String> skills;
  final double rating;
  final int totalRatings;
  final bool isAvailable;
  final String bio;
  final int experienceYears; 


  final Map<String, dynamic> metadata;

  UserModel({
    required this.uid,
    required this.phoneNumber,
    this.email = '',
    required this.name,
    required this.role,
    this.profilePicUrl = '',
    required this.createdAt,
    this.isOnboarded = false,
    this.isApproved = false,
    this.isRejected = false,
    this.rejectionReason,
    this.idNumber = '',
    this.nationalIdImageUrl = '',
    this.skills = const [],
    this.rating = 5.0,
    this.totalRatings = 0,
    this.isAvailable = true,
    this.bio = '',
    this.experienceYears = 0,
    this.metadata = const {},
  });

  factory UserModel.fromMap(Map<String, dynamic> map) {
    // 1. SAFELY PARSE DATE (Handles Firestore Timestamp, int, String, and null)
    DateTime parsedDate = DateTime.now();
    if (map['createdAt'] != null) {
      if (map['createdAt'] is int) {
        parsedDate = DateTime.fromMillisecondsSinceEpoch(map['createdAt']);
      } else if (map['createdAt'] is String) {
        parsedDate = DateTime.tryParse(map['createdAt']) ?? DateTime.now();
      } else if (map['createdAt'] is Timestamp) {
        parsedDate = (map['createdAt'] as Timestamp).toDate();
      } else {
        try {
          parsedDate = (map['createdAt'] as dynamic).toDate();
        } catch (_) {
          parsedDate = DateTime.now();
        }
      }
    }

    return UserModel(
      uid: map['uid'] ?? '',
      phoneNumber: map['phoneNumber'] ?? map['phone'] ?? '',
      email: map['email'] ?? '',
      name: map['name'] ?? map['fullName'] ?? '',
      role: map['role'] ?? 'client',
      profilePicUrl: map['profilePicUrl'] ?? map['avatarUrl'] ?? '',
      createdAt: parsedDate,
      isOnboarded: map['isOnboarded'] ?? false,
      isApproved: map['isApproved'] ?? false,
      isRejected: map['isRejected'] ?? false,
      rejectionReason: map['rejectionReason'],
      idNumber: map['idNumber'] ?? '',
      nationalIdImageUrl:
          map['nationalIdImageUrl'] ??
          map['nationalIdUrl'] ??
          map['idImageUrl'] ??
          '',
      skills: map['skills'] != null ? List<String>.from(map['skills']) : [],
      rating: (map['rating'] as num?)?.toDouble() ?? 5.0,
      totalRatings: (map['totalRatings'] as num?)?.toInt() ?? 0,
      isAvailable: map['isAvailable'] ?? true,
      bio: map['bio'] ?? '',
      experienceYears: (map['experienceYears'] as num?)?.toInt() ?? 0,
      metadata: map['metadata'] != null
          ? Map<String, dynamic>.from(map['metadata'])
          : {},
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'uid': uid,
      'phoneNumber': phoneNumber,
      'email': email,
      'name': name,
      'role': role,
      'profilePicUrl': profilePicUrl,
      'createdAt': createdAt.millisecondsSinceEpoch,
      'isOnboarded': isOnboarded,
      'isApproved': isApproved,
      'isRejected': isRejected,
      'rejectionReason': rejectionReason,
      'idNumber': idNumber,
      'nationalIdImageUrl': nationalIdImageUrl,
      'skills': skills,
      'rating': rating,
      'totalRatings': totalRatings,
      'isAvailable': isAvailable,
      'bio': bio,
      'experienceYears': experienceYears,
      'metadata': metadata,
    };
  }

  UserModel copyWith({
    String? uid,
    String? phoneNumber,
    String? email,
    String? name,
    String? role,
    String? profilePicUrl,
    DateTime? createdAt,
    bool? isOnboarded,
    bool? isApproved,
    bool? isRejected,
    String? rejectionReason,
    String? idNumber,
    String? nationalIdImageUrl,
    List<String>? skills,
    double? rating,
    int? totalRatings,
    bool? isAvailable,
    String? bio,
    int? experienceYears,
    Map<String, dynamic>? metadata,
  }) {
    return UserModel(
      uid: uid ?? this.uid,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      email: email ?? this.email,
      name: name ?? this.name,
      role: role ?? this.role,
      profilePicUrl: profilePicUrl ?? this.profilePicUrl,
      createdAt: createdAt ?? this.createdAt,
      isOnboarded: isOnboarded ?? this.isOnboarded,
      isApproved: isApproved ?? this.isApproved,
      isRejected: isRejected ?? this.isRejected,
      rejectionReason: rejectionReason ?? this.rejectionReason,
      idNumber: idNumber ?? this.idNumber,
      nationalIdImageUrl: nationalIdImageUrl ?? this.nationalIdImageUrl,
      skills: skills ?? this.skills,
      rating: rating ?? this.rating,
      totalRatings: totalRatings ?? this.totalRatings,
      isAvailable: isAvailable ?? this.isAvailable,
      bio: bio ?? this.bio,
      experienceYears: experienceYears ?? this.experienceYears,
      metadata: metadata ?? this.metadata,
    );
  }
}
