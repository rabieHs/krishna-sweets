import 'dart:io';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/logging/app_logger.dart';

class StorageService {
  StorageService(this._storage);
  final FirebaseStorage _storage;

  String _uniqueName(String path) {
    final ext = path.split('.').last;
    final ts = DateTime.now().microsecondsSinceEpoch;
    return '$ts.$ext';
  }

  /// Uploads [file] under `products/{productId}/{ts}.jpg` and returns the
  /// public download URL.
  Future<String> uploadProductImage(String productId, File file) async {
    final ref = _storage.ref('products/$productId/${_uniqueName(file.path)}');
    await ref.putFile(file);
    return ref.getDownloadURL();
  }

  Future<String> uploadCategoryImage(String categoryId, File file) async {
    final ref =
        _storage.ref('categories/$categoryId/${_uniqueName(file.path)}');
    await ref.putFile(file);
    return ref.getDownloadURL();
  }

  Future<void> delete(String url) async {
    try {
      await _storage.refFromURL(url).delete();
    } catch (e, s) {
      // Best-effort deletion — the file may already be gone.
      AppLogger.error('storage.delete', error: e, stack: s,
          context: {'url': url});
    }
  }
}

final storageServiceProvider = Provider<StorageService>((ref) {
  return StorageService(FirebaseStorage.instance);
});
