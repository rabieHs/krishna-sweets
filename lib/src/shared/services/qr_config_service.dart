import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'firestore_paths.dart';

/// Admin-managed QR code shown on the Contact screen. Mirrors the
/// SplashConfig pattern: a single optional `imageUrl`. When unset, the
/// Contact screen falls back to the bundled `assets/images/qr.png`.
class QrConfig {
  final String? imageUrl;

  const QrConfig({this.imageUrl});

  factory QrConfig.fromMap(Map<String, dynamic>? data) {
    final d = data ?? const <String, dynamic>{};
    final url = (d['imageUrl'] as String?)?.trim();
    return QrConfig(imageUrl: (url == null || url.isEmpty) ? null : url);
  }

  Map<String, dynamic> toMap() => {'imageUrl': imageUrl};
}

class QrConfigService {
  QrConfigService(this._db, this._storage);
  final FirebaseFirestore _db;
  final FirebaseStorage _storage;

  DocumentReference<Map<String, dynamic>> get _ref =>
      _db.doc(FirestorePaths.qrConfig());

  Stream<QrConfig> watch() {
    return _ref.snapshots().map((s) => QrConfig.fromMap(s.data()));
  }

  Future<String> uploadImage(File file) async {
    final ext = file.path.split('.').last;
    final ts = DateTime.now().microsecondsSinceEpoch;
    final ref = _storage.ref('qr/$ts.$ext');
    await ref.putFile(file);
    return ref.getDownloadURL();
  }

  Future<void> setImage(String? url) async {
    await _ref.set(
      {'imageUrl': url},
      SetOptions(merge: true),
    );
  }
}

final qrConfigServiceProvider = Provider<QrConfigService>((ref) {
  return QrConfigService(
    FirebaseFirestore.instance,
    FirebaseStorage.instance,
  );
});

final qrConfigStreamProvider = StreamProvider<QrConfig>((ref) {
  return ref.watch(qrConfigServiceProvider).watch();
});
