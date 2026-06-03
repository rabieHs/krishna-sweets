/// Delivery option chosen by the customer at checkout.
///   * `standard` / `express` — fixed-price parcel shipments.
///   * `home`                 — distance-based delivery to the door.
enum DeliveryOption { standard, express, home }

extension DeliveryOptionX on DeliveryOption {
  String labelEn() => switch (this) {
        DeliveryOption.standard => 'Standard Parcel Delivery',
        DeliveryOption.express => 'Express Parcel Delivery',
        DeliveryOption.home => 'Home Delivery',
      };

  String labelFr() => switch (this) {
        DeliveryOption.standard => 'Livraison standard',
        DeliveryOption.express => 'Livraison express',
        DeliveryOption.home => 'Livraison à domicile',
      };

  String etaEn() => switch (this) {
        DeliveryOption.standard => '5–7 days',
        DeliveryOption.express => '2–3 days',
        DeliveryOption.home => '2–4 days',
      };

  String etaFr() => switch (this) {
        DeliveryOption.standard => '5–7 jours',
        DeliveryOption.express => '2–3 jours',
        DeliveryOption.home => '2–4 jours',
      };

  bool get isParcel =>
      this == DeliveryOption.standard || this == DeliveryOption.express;
}

/// Payment method chosen by the customer at checkout.
enum PaymentMethod { cashOnDelivery, card }

extension PaymentMethodX on PaymentMethod {
  String labelEn() => switch (this) {
        PaymentMethod.cashOnDelivery => 'Cash on delivery',
        PaymentMethod.card => 'Card payment',
      };

  String labelFr() => switch (this) {
        PaymentMethod.cashOnDelivery => 'Paiement à la livraison',
        PaymentMethod.card => 'Paiement par carte',
      };
}

/// Admin-managed delivery configuration. Stored in `config/delivery`.
///
/// Three options, two pricing models:
///   * Standard / Express → fixed price (`standardPrice` / `expressPrice`),
///     both eligible for damage compensation (`damageCompensation`) shown
///     to the customer at checkout and on the order receipt.
///   * Home Delivery → distance-based:
///       Within `homeFreeRadiusKm` → free.
///       Beyond, ceil(extra / homeBracketKm) brackets × homePerBracketPrice.
///     Example with defaults (25 / 10 / €5):
///       0–25 km  → free
///       26–35 km → +€5
///       36–45 km → +€10
class DeliveryConfig {
  // Parcel options (fixed price)
  final double standardPrice;
  final double expressPrice;

  /// Compensation amount disclosed to the customer for parcel options
  /// (Standard + Express). Pure information — not added to or subtracted
  /// from the total. Admin-editable, default €5.
  final double damageCompensation;

  // Home Delivery (distance-based)
  final double homeFreeRadiusKm;
  final double homeBracketKm;
  final double homePerBracketPrice;

  // Tax
  final double vatRate; // 0.055 = 5.5%

  const DeliveryConfig({
    this.standardPrice = 5,
    this.expressPrice = 8,
    this.damageCompensation = 5,
    this.homeFreeRadiusKm = 25,
    this.homeBracketKm = 10,
    this.homePerBracketPrice = 5,
    this.vatRate = 0.055,
  });

  factory DeliveryConfig.fromMap(Map<String, dynamic>? data) {
    final d = data ?? const <String, dynamic>{};
    return DeliveryConfig(
      standardPrice: (d['standardPrice'] as num?)?.toDouble() ?? 5,
      expressPrice: (d['expressPrice'] as num?)?.toDouble() ?? 8,
      damageCompensation:
          (d['damageCompensation'] as num?)?.toDouble() ?? 5,
      homeFreeRadiusKm:
          (d['homeFreeRadiusKm'] as num?)?.toDouble() ?? 25,
      homeBracketKm: (d['homeBracketKm'] as num?)?.toDouble() ?? 10,
      homePerBracketPrice:
          (d['homePerBracketPrice'] as num?)?.toDouble() ?? 5,
      vatRate: (d['vatRate'] as num?)?.toDouble() ?? 0.055,
    );
  }

  Map<String, dynamic> toMap() => {
        'standardPrice': standardPrice,
        'expressPrice': expressPrice,
        'damageCompensation': damageCompensation,
        'homeFreeRadiusKm': homeFreeRadiusKm,
        'homeBracketKm': homeBracketKm,
        'homePerBracketPrice': homePerBracketPrice,
        'vatRate': vatRate,
      };

  /// Fee for a given option. Standard + Express are fixed prices; Home
  /// Delivery is distance-based (free within the radius, then per-bracket).
  /// `distanceKm` is required for Home, ignored for the others.
  double feeFor(DeliveryOption option, {double? distanceKm}) {
    switch (option) {
      case DeliveryOption.standard:
        return standardPrice;
      case DeliveryOption.express:
        return expressPrice;
      case DeliveryOption.home:
        final d = distanceKm ?? double.nan;
        if (d.isNaN || d <= homeFreeRadiusKm) return 0;
        final extra = d - homeFreeRadiusKm;
        final brackets = (extra / homeBracketKm).ceil();
        return brackets * homePerBracketPrice;
    }
  }
}

/// Admin-managed payment configuration. Stored in `config/payments`.
class PaymentConfig {
  final bool stripeEnabled;
  final String? stripePublishableKey;
  final String? stripeSecretKey;

  const PaymentConfig({
    this.stripeEnabled = false,
    this.stripePublishableKey,
    this.stripeSecretKey,
  });

  factory PaymentConfig.fromMap(Map<String, dynamic>? data) {
    final d = data ?? const <String, dynamic>{};
    return PaymentConfig(
      stripeEnabled: d['stripeEnabled'] as bool? ?? false,
      stripePublishableKey: d['stripePublishableKey'] as String?,
      stripeSecretKey: d['stripeSecretKey'] as String?,
    );
  }

  Map<String, dynamic> toMap() => {
        'stripeEnabled': stripeEnabled,
        'stripePublishableKey': stripePublishableKey,
        'stripeSecretKey': stripeSecretKey,
      };
}
