import 'package:cloud_firestore/cloud_firestore.dart';

/// How the product is sold. `piece` = single price * quantity.
/// `weight` = customer picks one of the 4 weight tiers, each with its own
/// price. The admin chooses this when creating the product.
enum SellBy { piece, weight }

/// One of the four supported weight tiers for weight-sold products.
enum WeightTier { g250, g500, kg1, kg2 }

extension WeightTierX on WeightTier {
  /// Stable wire key — used as the Firestore field name and the cart-item
  /// `weight` payload, so renames here would break old data.
  String get key => switch (this) {
        WeightTier.g250 => '250g',
        WeightTier.g500 => '500g',
        WeightTier.kg1 => '1kg',
        WeightTier.kg2 => '2kg',
      };

  String get label => switch (this) {
        WeightTier.g250 => '250 g',
        WeightTier.g500 => '500 g',
        WeightTier.kg1 => '1 kg',
        WeightTier.kg2 => '2 kg',
      };

  static WeightTier? fromKey(String? k) {
    if (k == null) return null;
    return switch (k) {
      '250g' => WeightTier.g250,
      '500g' => WeightTier.g500,
      '1kg' => WeightTier.kg1,
      '2kg' => WeightTier.kg2,
      _ => null,
    };
  }
}

class Product {
  final String id;
  final String nameEn;
  final String nameFr;
  final String descEn;
  final String descFr;

  /// Used when [sellBy] is `piece`. For weight-sold products this is kept as
  /// a fallback (the lowest configured tier) but the cart line uses the
  /// per-tier price.
  final double price;
  final String currency;
  final List<String> images;
  final String categoryId;
  final int stock;
  final bool isBestseller;
  final bool isNewArrival;
  final bool isFestive;
  final double rating;
  final int reviewCount;
  final DateTime createdAt;

  final SellBy sellBy;

  /// Per-tier prices when [sellBy] is `weight`. Each tier is optional — the
  /// admin can offer just 500g and 1kg if they want. UI only shows tiers
  /// that are present + non-zero.
  final Map<WeightTier, double> weightPrices;

  Product({
    required this.id,
    required this.nameEn,
    required this.nameFr,
    required this.descEn,
    required this.descFr,
    required this.price,
    this.currency = 'EUR',
    this.images = const [],
    required this.categoryId,
    this.stock = 0,
    this.isBestseller = false,
    this.isNewArrival = false,
    this.isFestive = false,
    this.rating = 0,
    this.reviewCount = 0,
    required this.createdAt,
    this.sellBy = SellBy.piece,
    this.weightPrices = const {},
  });

  bool get inStock => stock > 0;
  String get mainImage => images.isNotEmpty ? images.first : '';
  bool get isWeight => sellBy == SellBy.weight;

  /// Tiers with a positive price, in canonical order (250g → 2kg).
  List<WeightTier> get availableWeights {
    return WeightTier.values
        .where((t) => (weightPrices[t] ?? 0) > 0)
        .toList();
  }

  /// Default tier shown selected on the product page. 1kg first; if not set,
  /// falls back to 2kg, then 500g, then 250g.
  WeightTier? get defaultWeight {
    const order = [
      WeightTier.kg1,
      WeightTier.kg2,
      WeightTier.g500,
      WeightTier.g250,
    ];
    for (final t in order) {
      if ((weightPrices[t] ?? 0) > 0) return t;
    }
    return null;
  }

  /// Weight in kilograms for each tier — used to compute per-kg pricing.
  static double _kgFor(WeightTier t) => switch (t) {
        WeightTier.g250 => 0.25,
        WeightTier.g500 => 0.5,
        WeightTier.kg1 => 1.0,
        WeightTier.kg2 => 2.0,
      };

  /// Price per kg, using the 1kg tier if configured, otherwise derived from
  /// any other configured tier (`tierPrice / tierWeightKg`). Returns null
  /// when no tier is set.
  double? get pricePerKg {
    if ((weightPrices[WeightTier.kg1] ?? 0) > 0) {
      return weightPrices[WeightTier.kg1];
    }
    for (final t in WeightTier.values) {
      final p = weightPrices[t] ?? 0;
      if (p > 0) return p / _kgFor(t);
    }
    return null;
  }

  /// Price the user should see on listings/cards.
  /// For weight-sold products → the per-kg price.
  double get displayPrice {
    if (sellBy == SellBy.weight) {
      return pricePerKg ?? price;
    }
    return price;
  }

  String localizedName(String lang) => lang == 'fr' ? nameFr : nameEn;
  String localizedDesc(String lang) => lang == 'fr' ? descFr : descEn;

  factory Product.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    final sellByStr = d['sellBy'] as String?;
    final sellBy =
        sellByStr == 'weight' ? SellBy.weight : SellBy.piece;

    final rawWeights = d['weightPrices'];
    final weightPrices = <WeightTier, double>{};
    if (rawWeights is Map) {
      for (final entry in rawWeights.entries) {
        final tier = WeightTierX.fromKey(entry.key as String?);
        final price = (entry.value as num?)?.toDouble();
        if (tier != null && price != null && price > 0) {
          weightPrices[tier] = price;
        }
      }
    }

    return Product(
      id: doc.id,
      nameEn: d['name_en'] as String? ?? '',
      nameFr: d['name_fr'] as String? ?? '',
      descEn: d['desc_en'] as String? ?? '',
      descFr: d['desc_fr'] as String? ?? '',
      price: (d['price'] as num?)?.toDouble() ?? 0,
      currency: d['currency'] as String? ?? 'EUR',
      images: (d['images'] as List?)?.cast<String>() ?? const [],
      categoryId: d['categoryId'] as String? ?? '',
      stock: (d['stock'] as num?)?.toInt() ?? 0,
      isBestseller: d['isBestseller'] as bool? ?? false,
      isNewArrival: d['isNewArrival'] as bool? ?? false,
      isFestive: d['isFestive'] as bool? ?? false,
      rating: (d['rating'] as num?)?.toDouble() ?? 0,
      reviewCount: (d['reviewCount'] as num?)?.toInt() ?? 0,
      createdAt: (d['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
      sellBy: sellBy,
      weightPrices: weightPrices,
    );
  }

  Map<String, dynamic> toMap() => {
        'name_en': nameEn,
        'name_fr': nameFr,
        'desc_en': descEn,
        'desc_fr': descFr,
        'price': price,
        'currency': currency,
        'images': images,
        'categoryId': categoryId,
        'stock': stock,
        'isBestseller': isBestseller,
        'isNewArrival': isNewArrival,
        'isFestive': isFestive,
        'rating': rating,
        'reviewCount': reviewCount,
        'createdAt': Timestamp.fromDate(createdAt),
        'sellBy': sellBy.name,
        'weightPrices': {
          for (final entry in weightPrices.entries)
            entry.key.key: entry.value,
        },
      };
}
