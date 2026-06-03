import 'product.dart';

class CartItem {
  final String productId;
  final String nameEn;
  final String nameFr;
  final String image;
  final double price;
  final int quantity;

  /// Wire key (`250g`, `500g`, `1kg`, `2kg`) when the line is for a
  /// weight-sold product. Null for piece-sold products.
  final String? weight;

  CartItem({
    required this.productId,
    required this.nameEn,
    required this.nameFr,
    required this.image,
    required this.price,
    this.quantity = 1,
    this.weight,
  });

  double get lineTotal => price * quantity;
  String localizedName(String lang) => lang == 'fr' ? nameFr : nameEn;

  /// Stable unique key — different weights of the same product become
  /// different cart lines.
  String get lineKey => weight == null ? productId : '$productId|$weight';

  /// Localized display name, with weight suffix when present.
  String displayName(String lang) {
    final base = localizedName(lang);
    if (weight == null) return base;
    final tier = WeightTierX.fromKey(weight);
    return tier == null ? base : '$base · ${tier.label}';
  }

  CartItem copyWith({int? quantity}) => CartItem(
        productId: productId,
        nameEn: nameEn,
        nameFr: nameFr,
        image: image,
        price: price,
        quantity: quantity ?? this.quantity,
        weight: weight,
      );

  factory CartItem.fromProduct(
    Product p, {
    int quantity = 1,
    WeightTier? tier,
  }) {
    final price =
        tier != null ? (p.weightPrices[tier] ?? p.price) : p.price;
    return CartItem(
      productId: p.id,
      nameEn: p.nameEn,
      nameFr: p.nameFr,
      image: p.mainImage,
      price: price,
      quantity: quantity,
      weight: tier?.key,
    );
  }

  factory CartItem.fromMap(Map<String, dynamic> m) => CartItem(
        productId: m['productId'] as String,
        nameEn: m['name_en'] as String? ?? '',
        nameFr: m['name_fr'] as String? ?? '',
        image: m['image'] as String? ?? '',
        price: (m['price'] as num).toDouble(),
        quantity: (m['quantity'] as num?)?.toInt() ?? 1,
        weight: m['weight'] as String?,
      );

  Map<String, dynamic> toMap() => {
        'productId': productId,
        'name_en': nameEn,
        'name_fr': nameFr,
        'image': image,
        'price': price,
        'quantity': quantity,
        'weight': weight,
      };
}
