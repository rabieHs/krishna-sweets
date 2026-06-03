import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/category.dart';
import '../models/order.dart';
import '../models/product.dart';
import 'firestore_paths.dart';

class AdminCatalogService {
  AdminCatalogService(this._db);
  final FirebaseFirestore _db;

  // ---- Products ----
  Stream<List<Product>> watchAllProducts() {
    return _db
        .collection(FirestorePaths.products())
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((s) => s.docs.map(Product.fromDoc).toList());
  }

  Future<String> createProduct(Product p) async {
    final ref =
        await _db.collection(FirestorePaths.products()).add(p.toMap());
    return ref.id;
  }

  Future<void> updateProduct(Product p) async {
    await _db
        .collection(FirestorePaths.products())
        .doc(p.id)
        .set(p.toMap(), SetOptions(merge: true));
  }

  Future<void> deleteProduct(String id) async {
    await _db.collection(FirestorePaths.products()).doc(id).delete();
  }

  // ---- Categories ----
  Stream<List<ProductCategory>> watchAllCategories() {
    return _db
        .collection(FirestorePaths.categories())
        .orderBy('order')
        .snapshots()
        .map((s) => s.docs.map(ProductCategory.fromDoc).toList());
  }

  Future<void> upsertCategory(ProductCategory c) async {
    if (c.id.isEmpty) {
      await _db.collection(FirestorePaths.categories()).add(c.toMap());
    } else {
      await _db
          .collection(FirestorePaths.categories())
          .doc(c.id)
          .set(c.toMap(), SetOptions(merge: true));
    }
  }

  Future<void> deleteCategory(String id) async {
    await _db.collection(FirestorePaths.categories()).doc(id).delete();
  }

  // ---- Orders ----
  Stream<List<AppOrder>> watchAllOrders() {
    return _db
        .collection(FirestorePaths.orders())
        .orderBy('createdAt', descending: true)
        .limit(200)
        .snapshots()
        .map((s) => s.docs.map(AppOrder.fromDoc).toList());
  }

  Future<void> updateOrderStatus(String orderId, OrderStatus status) async {
    await _db.collection(FirestorePaths.orders()).doc(orderId).update({
      'status': status.name,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}

final adminCatalogServiceProvider = Provider<AdminCatalogService>((ref) {
  return AdminCatalogService(FirebaseFirestore.instance);
});

final adminProductsStreamProvider = StreamProvider<List<Product>>((ref) {
  return ref.watch(adminCatalogServiceProvider).watchAllProducts();
});

final adminCategoriesStreamProvider =
    StreamProvider<List<ProductCategory>>((ref) {
  return ref.watch(adminCatalogServiceProvider).watchAllCategories();
});

final adminOrdersStreamProvider = StreamProvider<List<AppOrder>>((ref) {
  return ref.watch(adminCatalogServiceProvider).watchAllOrders();
});
