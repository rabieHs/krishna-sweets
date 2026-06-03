import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/delivery.dart';
import 'firestore_paths.dart';

class DeliveryConfigService {
  DeliveryConfigService(this._db);
  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> get _ref =>
      _db.doc(FirestorePaths.deliveryConfig());

  Stream<DeliveryConfig> watch() {
    return _ref.snapshots().map((s) => DeliveryConfig.fromMap(s.data()));
  }

  Future<void> save(DeliveryConfig config) async {
    await _ref.set(config.toMap(), SetOptions(merge: true));
  }
}

final deliveryConfigServiceProvider =
    Provider<DeliveryConfigService>((ref) {
  return DeliveryConfigService(FirebaseFirestore.instance);
});

final deliveryConfigStreamProvider = StreamProvider<DeliveryConfig>((ref) {
  return ref.watch(deliveryConfigServiceProvider).watch();
});
