import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/category.dart';
import '../models/product.dart';
import 'firestore_paths.dart';

class CatalogService {
  CatalogService(this._db);
  final FirebaseFirestore _db;

  Stream<List<ProductCategory>> watchCategories() {
    return _db
        .collection(FirestorePaths.categories())
        .where('active', isEqualTo: true)
        .orderBy('order')
        .snapshots()
        .map((s) => s.docs.map(ProductCategory.fromDoc).toList());
  }

  Stream<List<Product>> watchProductsByCategory(String categoryId) {
    return _db
        .collection(FirestorePaths.products())
        .where('categoryId', isEqualTo: categoryId)
        .snapshots()
        .map((s) => s.docs.map(Product.fromDoc).toList());
  }

  Stream<List<Product>> watchBestsellers({int limit = 10}) {
    return _db
        .collection(FirestorePaths.products())
        .where('isBestseller', isEqualTo: true)
        .limit(limit)
        .snapshots()
        .map((s) => s.docs.map(Product.fromDoc).toList());
  }

  Stream<List<Product>> watchNewArrivals({int limit = 10}) {
    return _db
        .collection(FirestorePaths.products())
        .where('isNewArrival', isEqualTo: true)
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .snapshots()
        .map((s) => s.docs.map(Product.fromDoc).toList());
  }

  Future<Product?> getProduct(String id) async {
    final snap = await _db
        .collection(FirestorePaths.products())
        .doc(id)
        .get();
    if (!snap.exists) return null;
    return Product.fromDoc(snap);
  }

  Future<List<Product>> search(String query) async {
    final lower = query.trim().toLowerCase();
    if (lower.isEmpty) return [];
    // simple client-side filter — swap for Algolia/Typesense later if scale grows
    final snap =
        await _db.collection(FirestorePaths.products()).limit(200).get();
    return snap.docs
        .map(Product.fromDoc)
        .where((p) =>
            p.nameEn.toLowerCase().contains(lower) ||
            p.nameFr.toLowerCase().contains(lower))
        .toList();
  }

  /// "You might also like" suggestions — products whose names share
  /// significant words with the current product. E.g. "Lait demi-écrémé"
  /// matches "Lait entier", "Lait bio", "Lait écrémé 500ml" but NOT
  /// "Yaourt nature". Returns up to [limit] products, ranked by how many
  /// words overlap (more overlap = more similar).
  Future<List<Product>> getRelated({
    required String currentProductId,
    required String currentNameEn,
    required String currentNameFr,
    int limit = 5,
  }) async {
    final keywords = <String>{
      ..._tokenize(currentNameEn),
      ..._tokenize(currentNameFr),
    };
    if (keywords.isEmpty) return const [];

    // Pull a batch — small catalog, fine to filter client-side.
    final snap =
        await _db.collection(FirestorePaths.products()).limit(200).get();

    final scored = <(Product, int)>[];
    for (final doc in snap.docs) {
      if (doc.id == currentProductId) continue;
      final p = Product.fromDoc(doc);
      final pTokens = <String>{
        ..._tokenize(p.nameEn),
        ..._tokenize(p.nameFr),
      };
      final score = pTokens.intersection(keywords).length;
      if (score > 0) scored.add((p, score));
    }

    // Higher overlap first; tiebreak by newer createdAt.
    scored.sort((a, b) {
      if (a.$2 != b.$2) return b.$2.compareTo(a.$2);
      return b.$1.createdAt.compareTo(a.$1.createdAt);
    });

    return scored.take(limit).map((e) => e.$1).toList();
  }

  /// Lower-case words ≥3 chars. Strips diacritics so "écrémé" matches
  /// "ecreme". Filters out small French/English filler words that would
  /// otherwise match unrelated products.
  static const _stopwords = {
    // French
    'le', 'la', 'les', 'un', 'une', 'des', 'du', 'de', 'au', 'aux',
    'et', 'ou', 'pour', 'avec', 'sans',
    // English
    'the', 'and', 'for', 'with', 'without',
  };

  static List<String> _tokenize(String s) {
    final lower = _stripDiacritics(s.toLowerCase());
    return lower
        .split(RegExp(r'[^a-z0-9]+'))
        .where((w) => w.length >= 3 && !_stopwords.contains(w))
        .toList();
  }

  static String _stripDiacritics(String input) {
    const accented = 'àâäáãåçèéêëìîïíòôöóõùûüúñÿ';
    const plain = 'aaaaaaceeeeiiiioooooouuuuny';
    final buffer = StringBuffer();
    for (final ch in input.split('')) {
      final i = accented.indexOf(ch);
      buffer.write(i == -1 ? ch : plain[i]);
    }
    return buffer.toString();
  }
}

final catalogServiceProvider = Provider<CatalogService>((ref) {
  return CatalogService(FirebaseFirestore.instance);
});

final categoriesStreamProvider =
    StreamProvider<List<ProductCategory>>((ref) {
  return ref.watch(catalogServiceProvider).watchCategories();
});

final bestsellersStreamProvider = StreamProvider<List<Product>>((ref) {
  return ref.watch(catalogServiceProvider).watchBestsellers();
});

final newArrivalsStreamProvider = StreamProvider<List<Product>>((ref) {
  return ref.watch(catalogServiceProvider).watchNewArrivals();
});
