import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/review.dart';
import 'firestore_paths.dart';

class ReviewService {
  ReviewService(this._db, this._auth);
  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  Stream<List<Review>> watch(String productId) {
    return _db
        .collection(FirestorePaths.reviews(productId))
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((s) => s.docs.map(Review.fromDoc).toList());
  }

  /// Writes a review and updates the aggregated rating/count on the product
  /// document in a single transaction.
  Future<void> submit({
    required String productId,
    required double rating,
    required String comment,
  }) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('Must be logged in to review');
    }
    final reviewsRef = _db
        .collection(FirestorePaths.reviews(productId))
        .doc(user.uid);
    final productRef = _db.doc(FirestorePaths.product(productId));

    await _db.runTransaction((tx) async {
      final productSnap = await tx.get(productRef);
      final existing = await tx.get(reviewsRef);

      final oldRating = existing.exists
          ? (existing.data()?['rating'] as num?)?.toDouble() ?? 0
          : 0.0;
      final currentAvg =
          (productSnap.data()?['rating'] as num?)?.toDouble() ?? 0;
      final currentCount =
          (productSnap.data()?['reviewCount'] as num?)?.toInt() ?? 0;

      double newAvg;
      int newCount;
      if (existing.exists) {
        newCount = currentCount;
        final sum = currentAvg * currentCount - oldRating + rating;
        newAvg = newCount == 0 ? 0 : sum / newCount;
      } else {
        newCount = currentCount + 1;
        newAvg = (currentAvg * currentCount + rating) / newCount;
      }

      tx.set(reviewsRef, {
        'userId': user.uid,
        'userName': user.displayName ?? 'Anonymous',
        'rating': rating,
        'comment': comment,
        'createdAt': FieldValue.serverTimestamp(),
      });
      tx.update(productRef, {
        'rating': newAvg,
        'reviewCount': newCount,
      });
    });
  }
}

final reviewServiceProvider = Provider<ReviewService>((ref) {
  return ReviewService(FirebaseFirestore.instance, FirebaseAuth.instance);
});

final reviewsStreamProvider =
    StreamProvider.family<List<Review>, String>((ref, productId) {
  return ref.watch(reviewServiceProvider).watch(productId);
});
