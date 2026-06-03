import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/contact_info.dart';
import 'firestore_paths.dart';

class ContactInfoService {
  ContactInfoService(this._db);
  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> get _ref =>
      _db.doc(FirestorePaths.contactConfig());

  Stream<ContactInfo> watch() {
    return _ref.snapshots().map((s) => ContactInfo.fromMap(s.data()));
  }

  Future<void> save(ContactInfo info) async {
    await _ref.set(info.toMap(), SetOptions(merge: true));
  }
}

final contactInfoServiceProvider = Provider<ContactInfoService>((ref) {
  return ContactInfoService(FirebaseFirestore.instance);
});

/// Live contact info, with sensible defaults when the doc doesn't exist yet
/// (so the public Contact screen still shows the original numbers + email
/// before the admin saves anything).
final contactInfoStreamProvider = StreamProvider<ContactInfo>((ref) {
  return ref.watch(contactInfoServiceProvider).watch().map((info) {
    if (info.email.isEmpty && info.phones.isEmpty) {
      return ContactInfo(
        email: 'info@krishnasweetsparis.com',
        phones: const [
          '06 98 78 15 41',
          '07 51 49 72 21',
          '06 05 91 60 07',
        ],
      );
    }
    return info;
  });
});
