import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/delivery.dart';
import 'firestore_paths.dart';

class PaymentConfigService {
  PaymentConfigService(this._db);
  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> get _ref =>
      _db.doc(FirestorePaths.paymentsConfig());

  Stream<PaymentConfig> watch() {
    return _ref.snapshots().map((s) => PaymentConfig.fromMap(s.data()));
  }

  Future<void> save(PaymentConfig config) async {
    await _ref.set(config.toMap(), SetOptions(merge: true));
  }

  Future<void> setStripeEnabled(bool enabled) async {
    await _ref.set(
      {'stripeEnabled': enabled},
      SetOptions(merge: true),
    );
  }
}

final paymentConfigServiceProvider =
    Provider<PaymentConfigService>((ref) {
  return PaymentConfigService(FirebaseFirestore.instance);
});

final paymentConfigStreamProvider = StreamProvider<PaymentConfig>((ref) {
  return ref.watch(paymentConfigServiceProvider).watch();
});
