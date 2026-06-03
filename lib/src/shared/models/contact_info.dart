import 'package:cloud_firestore/cloud_firestore.dart';

/// Editable contact info shown on the public Contact screen. Email + phones
/// are admin-managed; address, hours, location remain hard-coded since they
/// reflect the physical store and don't change.
class ContactInfo {
  final String email;
  final List<String> phones;

  ContactInfo({
    required this.email,
    required this.phones,
  });

  factory ContactInfo.empty() => ContactInfo(email: '', phones: const []);

  factory ContactInfo.fromMap(Map<String, dynamic>? data) {
    final d = data ?? const <String, dynamic>{};
    final phones = (d['phones'] as List?)
            ?.cast<String>()
            .where((p) => p.trim().isNotEmpty)
            .toList() ??
        const <String>[];
    return ContactInfo(
      email: (d['email'] as String?) ?? '',
      phones: phones,
    );
  }

  factory ContactInfo.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) =>
      ContactInfo.fromMap(doc.data());

  Map<String, dynamic> toMap() => {
        'email': email,
        'phones': phones,
      };
}
