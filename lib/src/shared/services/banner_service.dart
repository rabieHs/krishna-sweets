import 'dart:io';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/banner.dart';
import 'firestore_paths.dart';

class BannerService {
  BannerService(this._db, this._storage);
  final FirebaseFirestore _db;
  final FirebaseStorage _storage;

  Stream<List<HomeBanner>> watchActive() {
    return _db
        .collection(FirestorePaths.banners())
        .where('active', isEqualTo: true)
        .orderBy('order')
        .snapshots()
        .map((s) => s.docs.map(HomeBanner.fromDoc).toList());
  }

  Stream<List<HomeBanner>> watchAll() {
    return _db
        .collection(FirestorePaths.banners())
        .orderBy('order')
        .snapshots()
        .map((s) => s.docs.map(HomeBanner.fromDoc).toList());
  }

  Future<String> upsert(HomeBanner b) async {
    if (b.id.isEmpty) {
      final ref =
          await _db.collection(FirestorePaths.banners()).add(b.toMap());
      return ref.id;
    }
    await _db
        .collection(FirestorePaths.banners())
        .doc(b.id)
        .set(b.toMap(), SetOptions(merge: true));
    return b.id;
  }

  Future<void> delete(String id) async {
    await _db.collection(FirestorePaths.banners()).doc(id).delete();
  }

  Future<String> uploadImage(String bannerId, File file) async {
    final ext = file.path.split('.').last;
    final ts = DateTime.now().microsecondsSinceEpoch;
    final ref = _storage.ref('banners/$bannerId/$ts.$ext');
    await ref.putFile(file);
    return ref.getDownloadURL();
  }
}

final bannerServiceProvider = Provider<BannerService>((ref) {
  return BannerService(FirebaseFirestore.instance, FirebaseStorage.instance);
});

/// Public stream — only active banners, used by Home screen.
final activeBannersStreamProvider =
    StreamProvider<List<HomeBanner>>((ref) {
  return ref.watch(bannerServiceProvider).watchActive();
});

/// Admin stream — all banners (including inactive).
final adminBannersStreamProvider =
    StreamProvider<List<HomeBanner>>((ref) {
  return ref.watch(bannerServiceProvider).watchAll();
});
