import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class RefundResult {
  RefundResult({required this.refundId});
  final String? refundId;
}

class RefundService {
  RefundService(this._functions);
  final FirebaseFunctions _functions;

  /// Called from the admin UI when approving a cancellation request. Returns
  /// the Stripe refund ID for card orders, or null for cash orders.
  Future<RefundResult> approveCancellationAndRefund(String orderId) async {
    final callable = _functions.httpsCallable('refundOrder');
    final res = await callable.call<Map<String, dynamic>>({
      'orderId': orderId,
    });
    final data = Map<String, dynamic>.from(res.data);
    return RefundResult(refundId: data['refundId'] as String?);
  }
}

final refundServiceProvider = Provider<RefundService>((ref) {
  return RefundService(FirebaseFunctions.instanceFor(region: 'us-central1'));
});
