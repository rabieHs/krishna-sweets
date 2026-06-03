import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/address.dart';
import 'auth_service.dart';
import 'firestore_paths.dart';

class AddressService {
  AddressService(this._db, this._auth);
  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  String get _uid => _auth.currentUser!.uid;

  Stream<List<DeliveryAddress>> watch() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return Stream.value(const []);
    return _db
        .collection(FirestorePaths.addresses(uid))
        .snapshots()
        .map((s) => s.docs.map(DeliveryAddress.fromDoc).toList());
  }

  Future<String> add(DeliveryAddress a) async {
    final ref = await _db
        .collection(FirestorePaths.addresses(_uid))
        .add(a.toMap());
    if (a.isDefault) await _setDefault(ref.id);
    return ref.id;
  }

  Future<void> update(DeliveryAddress a) async {
    await _db
        .collection(FirestorePaths.addresses(_uid))
        .doc(a.id)
        .set(a.toMap());
    if (a.isDefault) await _setDefault(a.id);
  }

  Future<void> delete(String id) async {
    await _db.collection(FirestorePaths.addresses(_uid)).doc(id).delete();
  }

  Future<void> _setDefault(String id) async {
    final batch = _db.batch();
    final snap =
        await _db.collection(FirestorePaths.addresses(_uid)).get();
    for (final doc in snap.docs) {
      batch.update(doc.reference, {'isDefault': doc.id == id});
    }
    await batch.commit();
  }
}

final addressServiceProvider = Provider<AddressService>((ref) {
  return AddressService(FirebaseFirestore.instance, FirebaseAuth.instance);
});

final addressesStreamProvider =
    StreamProvider<List<DeliveryAddress>>((ref) {
  ref.watch(authStateProvider);
  return ref.watch(addressServiceProvider).watch();
});
