import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'firestore_paths.dart';

/// Admin-managed splash screen image. Stored in `config/splash` with a single
/// `imageUrl` field. When unset, the in-app splash falls back to the bundled
/// asset.
class SplashConfig {
  final String? imageUrl;

  const SplashConfig({this.imageUrl});

  factory SplashConfig.fromMap(Map<String, dynamic>? data) {
    final d = data ?? const <String, dynamic>{};
    final url = (d['imageUrl'] as String?)?.trim();
    return SplashConfig(imageUrl: (url == null || url.isEmpty) ? null : url);
  }

  Map<String, dynamic> toMap() => {'imageUrl': imageUrl};
}

class SplashConfigService {
  SplashConfigService(this._db, this._storage);
  final FirebaseFirestore _db;
  final FirebaseStorage _storage;

  DocumentReference<Map<String, dynamic>> get _ref =>
      _db.doc(FirestorePaths.splashConfig());

  Stream<SplashConfig> watch() {
    return _ref.snapshots().map((s) => SplashConfig.fromMap(s.data()));
  }

  Future<String> uploadImage(File file) async {
    final ext = file.path.split('.').last;
    final ts = DateTime.now().microsecondsSinceEpoch;
    final ref = _storage.ref('splash/$ts.$ext');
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

final splashConfigServiceProvider = Provider<SplashConfigService>((ref) {
  return SplashConfigService(
    FirebaseFirestore.instance,
    FirebaseStorage.instance,
  );
});

final splashConfigStreamProvider = StreamProvider<SplashConfig>((ref) {
  return ref.watch(splashConfigServiceProvider).watch();
});
