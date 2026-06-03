import 'package:cloud_firestore/cloud_firestore.dart';

class HomeBanner {
  final String id;
  final String imageUrl;
  final String titleEn;
  final String titleFr;
  final String? subtitleEn;
  final String? subtitleFr;
  final int order;
  final bool active;

  HomeBanner({
    required this.id,
    required this.imageUrl,
    this.titleEn = '',
    this.titleFr = '',
    this.subtitleEn,
    this.subtitleFr,
    this.order = 0,
    this.active = true,
  });

  String localizedTitle(String lang) => lang == 'fr' ? titleFr : titleEn;
  String? localizedSubtitle(String lang) =>
      lang == 'fr' ? subtitleFr : subtitleEn;

  factory HomeBanner.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? {};
    return HomeBanner(
      id: doc.id,
      imageUrl: d['imageUrl'] as String? ?? '',
      titleEn: d['title_en'] as String? ?? '',
      titleFr: d['title_fr'] as String? ?? '',
      subtitleEn: d['subtitle_en'] as String?,
      subtitleFr: d['subtitle_fr'] as String?,
      order: (d['order'] as num?)?.toInt() ?? 0,
      active: d['active'] as bool? ?? true,
    );
  }

  Map<String, dynamic> toMap() => {
        'imageUrl': imageUrl,
        'title_en': titleEn,
        'title_fr': titleFr,
        'subtitle_en': subtitleEn,
        'subtitle_fr': subtitleFr,
        'order': order,
        'active': active,
      };
}
