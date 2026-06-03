import 'package:cloud_firestore/cloud_firestore.dart';

class ProductCategory {
  final String id;
  final String nameEn;
  final String nameFr;
  final String? imageUrl;
  final int order;
  final bool active;

  ProductCategory({
    required this.id,
    required this.nameEn,
    required this.nameFr,
    this.imageUrl,
    this.order = 0,
    this.active = true,
  });

  String localizedName(String lang) => lang == 'fr' ? nameFr : nameEn;

  factory ProductCategory.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return ProductCategory(
      id: doc.id,
      nameEn: d['name_en'] as String? ?? '',
      nameFr: d['name_fr'] as String? ?? '',
      imageUrl: d['imageUrl'] as String?,
      order: (d['order'] as num?)?.toInt() ?? 0,
      active: d['active'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toMap() => {
        'name_en': nameEn,
        'name_fr': nameFr,
        'imageUrl': imageUrl,
        'order': order,
        'active': active,
      };
}
