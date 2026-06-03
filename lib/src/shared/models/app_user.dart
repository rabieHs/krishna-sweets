import 'package:cloud_firestore/cloud_firestore.dart';

enum UserRole { customer, admin }

class AppUser {
  final String uid;
  final String email;
  final String? name;
  final String? phone;
  final UserRole role;
  final String language;
  final String? fcmToken;
  final DateTime createdAt;

  AppUser({
    required this.uid,
    required this.email,
    this.name,
    this.phone,
    this.role = UserRole.customer,
    this.language = 'en',
    this.fcmToken,
    required this.createdAt,
  });

  bool get isAdmin => role == UserRole.admin;

  factory AppUser.fromMap(String uid, Map<String, dynamic> data) {
    return AppUser(
      uid: uid,
      email: data['email'] as String? ?? '',
      name: data['name'] as String?,
      phone: data['phone'] as String?,
      role: (data['role'] as String?) == 'admin'
          ? UserRole.admin
          : UserRole.customer,
      language: data['language'] as String? ?? 'en',
      fcmToken: data['fcmToken'] as String?,
      createdAt: (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() => {
        'email': email,
        'name': name,
        'phone': phone,
        'role': role.name,
        'language': language,
        'fcmToken': fcmToken,
        'createdAt': Timestamp.fromDate(createdAt),
      };
}
