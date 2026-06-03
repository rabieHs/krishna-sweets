import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../models/address.dart';
import '../models/cart_item.dart';
import '../models/delivery.dart';
import '../models/order.dart';
import 'auth_service.dart';
import 'firestore_paths.dart';

class OrderService {
  OrderService(this._db, this._auth);
  final FirebaseFirestore _db;
  final FirebaseAuth _auth;

  /// Writes the order with the chosen delivery option, computed VAT and grand
  /// total. Pre-Stripe, payment is always `cashOnDelivery` and the order's
  /// `payment_status` stays `pending` until the admin/owner confirms cash
  /// receipt or Stripe fires its webhook.
  ///
  /// Also writes a sibling doc to `admin_notifications/` so a Cloud Function
  /// (deployed) fans it out to all admin FCM devices.
  Future<String> placeOrder({
    required List<CartItem> items,
    required DeliveryAddress address,
    required DeliveryOption deliveryOption,
    required double deliveryFee,
    required double vatRate,
    required PaymentMethod paymentMethod,
    required String whatsappPhone,
    String? paymentIntentId,
    PaymentStatus paymentStatus = PaymentStatus.pending,
  }) async {
    final user = _auth.currentUser;
    if (user == null) {
      throw StateError('Must be logged in to place an order');
    }

    final subtotal = items.fold<double>(0, (acc, i) => acc + i.lineTotal);
    final taxable = subtotal + deliveryFee;
    final vatAmount = (taxable * vatRate);
    final total = taxable + vatAmount;

    final order = AppOrder(
      id: '',
      userId: user.uid,
      items: items,
      subtotal: subtotal,
      deliveryOption: deliveryOption,
      deliveryFee: deliveryFee,
      vatRate: vatRate,
      vatAmount: vatAmount,
      total: total,
      address: address,
      whatsappPhone: whatsappPhone,
      paymentMethod: paymentMethod,
      paymentStatus: paymentStatus,
      paymentIntentId: paymentIntentId,
      createdAt: DateTime.now(),
    );
    final ref =
        await _db.collection(FirestorePaths.orders()).add(order.toMap());

    // Trigger doc for the admin push fan-out Cloud Function.
    try {
      await _db.collection(FirestorePaths.adminNotifications()).add({
        'type': 'new_order',
        'orderId': ref.id,
        'userId': user.uid,
        'customerName': address.fullName,
        'total': total,
        'itemCount': items.length,
        'createdAt': FieldValue.serverTimestamp(),
        'delivered': false,
      });
    } catch (_) {
      // Non-fatal — the order itself was placed successfully.
    }

    return ref.id;
  }

  Stream<List<AppOrder>> watchMyOrders() {
    final uid = _auth.currentUser?.uid;
    if (uid == null) return Stream.value(const []);
    return _db
        .collection(FirestorePaths.orders())
        .where('userId', isEqualTo: uid)
        .orderBy('createdAt', descending: true)
        .snapshots()
        .map((s) => s.docs.map(AppOrder.fromDoc).toList());
  }

  Future<AppOrder?> getOrder(String id) async {
    final snap = await _db.collection(FirestorePaths.orders()).doc(id).get();
    if (!snap.exists) return null;
    return AppOrder.fromDoc(snap);
  }

  Stream<AppOrder?> watchOrder(String id) {
    return _db
        .collection(FirestorePaths.orders())
        .doc(id)
        .snapshots()
        .map((s) => s.exists ? AppOrder.fromDoc(s) : null);
  }

  /// Customer asks to cancel — flips the order to `cancellationRequested`
  /// and remembers the previous status so the admin can restore it on
  /// decline. Allowed only on the customer's own order, in a non-terminal
  /// state.
  Future<void> requestCancellation(String orderId) async {
    final uid = _auth.currentUser?.uid;
    if (uid == null) {
      throw StateError('Must be logged in.');
    }
    final ref = _db.collection(FirestorePaths.orders()).doc(orderId);
    final snap = await ref.get();
    if (!snap.exists) throw StateError('Order not found.');
    final order = AppOrder.fromDoc(snap);
    if (order.userId != uid) {
      throw StateError('You can only cancel your own orders.');
    }
    if (order.status == OrderStatus.delivered ||
        order.status == OrderStatus.cancelled ||
        order.status == OrderStatus.cancellationRequested) {
      throw StateError(
        'This order can\'t be cancelled in its current state.',
      );
    }
    await ref.update({
      'statusBeforeCancellationRequest': order.status.name,
      'status': OrderStatus.cancellationRequested.name,
      'cancellationDeclineReason': FieldValue.delete(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  /// Admin declines — restore prior status, store the reason for the user.
  Future<void> declineCancellation(
    String orderId, {
    required String reason,
  }) async {
    final ref = _db.collection(FirestorePaths.orders()).doc(orderId);
    final snap = await ref.get();
    if (!snap.exists) return;
    final order = AppOrder.fromDoc(snap);
    final restored = order.statusBeforeCancellationRequest ??
        OrderStatus.pending;
    await ref.update({
      'status': restored.name,
      'statusBeforeCancellationRequest': FieldValue.delete(),
      'cancellationDeclineReason': reason,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }
}

final orderServiceProvider = Provider<OrderService>((ref) {
  return OrderService(FirebaseFirestore.instance, FirebaseAuth.instance);
});

final myOrdersStreamProvider = StreamProvider<List<AppOrder>>((ref) {
  ref.watch(authStateProvider);
  return ref.watch(orderServiceProvider).watchMyOrders();
});
