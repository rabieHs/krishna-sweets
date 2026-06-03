import 'package:cloud_firestore/cloud_firestore.dart';
import 'cart_item.dart';
import 'address.dart';
import 'delivery.dart';

enum OrderStatus {
  pending,
  confirmed,
  ready,
  delivered,
  cancelled,
  cancellationRequested,
}

enum PaymentStatus { pending, paid, refunded, failed }

class AppOrder {
  final String id;
  final String userId;
  final List<CartItem> items;

  /// Subtotal of products only (without delivery + VAT). Kept for back-compat
  /// alongside `total` (== grandTotal).
  final double subtotal;

  /// Delivery option chosen at checkout.
  final DeliveryOption deliveryOption;
  final double deliveryFee;

  /// VAT applied to (subtotal + deliveryFee). E.g. 5.5 % in France.
  final double vatRate;
  final double vatAmount;

  /// Final amount the customer pays. Equal to subtotal + deliveryFee + vat.
  final double total;

  final String currency;
  final DeliveryAddress address;

  /// WhatsApp number captured at checkout (defaults to address.phone).
  final String whatsappPhone;

  final OrderStatus status;
  final PaymentMethod paymentMethod;
  final PaymentStatus paymentStatus;
  final String? paymentIntentId;
  final String? refundId;
  final DateTime createdAt;
  final DateTime? updatedAt;

  /// Status the order was in when the customer requested cancellation. Used
  /// to restore it if the admin declines. Null when no request is pending or
  /// the order has been fully cancelled.
  final OrderStatus? statusBeforeCancellationRequest;

  /// Reason given by the admin when declining a cancellation request. Cleared
  /// the next time the customer requests cancellation again.
  final String? cancellationDeclineReason;

  AppOrder({
    required this.id,
    required this.userId,
    required this.items,
    required this.subtotal,
    this.deliveryOption = DeliveryOption.standard,
    this.deliveryFee = 0,
    this.vatRate = 0.055,
    this.vatAmount = 0,
    required this.total,
    this.currency = 'EUR',
    required this.address,
    this.whatsappPhone = '',
    this.status = OrderStatus.pending,
    this.paymentMethod = PaymentMethod.cashOnDelivery,
    this.paymentStatus = PaymentStatus.pending,
    this.paymentIntentId,
    this.refundId,
    required this.createdAt,
    this.updatedAt,
    this.statusBeforeCancellationRequest,
    this.cancellationDeclineReason,
  });

  factory AppOrder.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};

    final total = (d['total'] as num?)?.toDouble() ?? 0;
    final subtotal = (d['subtotal'] as num?)?.toDouble() ?? total;

    return AppOrder(
      id: doc.id,
      userId: d['userId'] as String? ?? '',
      items: ((d['items'] as List?) ?? [])
          .map((e) => CartItem.fromMap(Map<String, dynamic>.from(e as Map)))
          .toList(),
      subtotal: subtotal,
      deliveryOption: DeliveryOption.values.firstWhere(
        (o) => o.name == (d['deliveryOption'] as String?),
        orElse: () => DeliveryOption.standard,
      ),
      deliveryFee: (d['deliveryFee'] as num?)?.toDouble() ?? 0,
      vatRate: (d['vatRate'] as num?)?.toDouble() ?? 0.055,
      vatAmount: (d['vatAmount'] as num?)?.toDouble() ?? 0,
      total: total,
      currency: d['currency'] as String? ?? 'EUR',
      address: DeliveryAddress(
        id: '',
        label: '',
        fullName: d['address']?['fullName'] as String? ?? '',
        phone: d['address']?['phone'] as String? ?? '',
        street: d['address']?['street'] as String? ?? '',
        city: d['address']?['city'] as String? ?? '',
        postalCode: d['address']?['postalCode'] as String? ?? '',
        country: d['address']?['country'] as String? ?? 'France',
        lat: (d['address']?['lat'] as num?)?.toDouble(),
        lng: (d['address']?['lng'] as num?)?.toDouble(),
      ),
      whatsappPhone: d['whatsappPhone'] as String? ??
          (d['address']?['phone'] as String? ?? ''),
      status: OrderStatus.values.firstWhere(
        (s) => s.name == (d['status'] as String?),
        orElse: () => OrderStatus.pending,
      ),
      paymentMethod: PaymentMethod.values.firstWhere(
        (p) => p.name == (d['paymentMethod'] as String?),
        orElse: () => PaymentMethod.cashOnDelivery,
      ),
      paymentStatus: PaymentStatus.values.firstWhere(
        (s) => s.name == (d['payment_status'] as String?),
        orElse: () => PaymentStatus.pending,
      ),
      paymentIntentId: d['paymentIntentId'] as String?,
      refundId: d['refundId'] as String?,
      createdAt: (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      updatedAt: (d['updatedAt'] as Timestamp?)?.toDate(),
      statusBeforeCancellationRequest: OrderStatus.values
          .where((s) =>
              s.name == (d['statusBeforeCancellationRequest'] as String?))
          .firstOrNull,
      cancellationDeclineReason:
          d['cancellationDeclineReason'] as String?,
    );
  }

  Map<String, dynamic> toMap() => {
        'userId': userId,
        'items': items.map((i) => i.toMap()).toList(),
        'subtotal': subtotal,
        'deliveryOption': deliveryOption.name,
        'deliveryFee': deliveryFee,
        'vatRate': vatRate,
        'vatAmount': vatAmount,
        'total': total,
        'currency': currency,
        'address': address.toMap(),
        'whatsappPhone': whatsappPhone,
        'status': status.name,
        'paymentMethod': paymentMethod.name,
        'payment_status': paymentStatus.name,
        'paymentIntentId': paymentIntentId,
        'refundId': refundId,
        'createdAt': Timestamp.fromDate(createdAt),
        'updatedAt': updatedAt != null ? Timestamp.fromDate(updatedAt!) : null,
        'statusBeforeCancellationRequest':
            statusBeforeCancellationRequest?.name,
        'cancellationDeclineReason': cancellationDeclineReason,
      };
}
