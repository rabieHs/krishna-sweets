import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/locale_controller.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/services/catalog_service.dart';
import '../../../shared/widgets/product_card.dart';

class OffersScreen extends ConsumerWidget {
  const OffersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final bestsellers = ref.watch(bestsellersStreamProvider);
    final lang = ref.watch(localeProvider).languageCode;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: Text(lang == 'fr' ? 'Offres' : 'Offers')),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          // Hero banner
          Container(
            margin: const EdgeInsets.all(Sp.md),
            height: 150,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(Rd.lg),
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppColors.navyDeep, AppColors.navy],
              ),
              boxShadow: AppShadows.raised,
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              children: [
                // Decorative element
                Positioned(
                  right: -20,
                  top: -20,
                  child: Container(
                    width: 120,
                    height: 120,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.gold.withAlpha(30),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(Sp.lg),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AppColors.gold,
                          borderRadius: BorderRadius.circular(Rd.full),
                        ),
                        child: Text(
                          lang == 'fr' ? '⭐ OFFRES SPÉCIALES' : '⭐ SPECIAL OFFERS',
                          style: AppTextStyles.badge.copyWith(
                            color: Colors.white,
                            fontSize: 10,
                          ),
                        ),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        lang == 'fr'
                            ? 'Nos meilleures\nventes du moment'
                            : 'Our best selling\nproducts',
                        style: AppTextStyles.displayMd.copyWith(
                          color: Colors.white,
                          height: 1.2,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Sp.md),
            child: Text(
              lang == 'fr' ? 'Top produits' : 'Top deals',
              style: AppTextStyles.titleLg,
            ),
          ),
          const SizedBox(height: Sp.sm),

          bestsellers.when(
            loading: () => const Center(
                child: Padding(
              padding: EdgeInsets.all(Sp.xl),
              child: CircularProgressIndicator(strokeWidth: 2),
            )),
            error: (e, _) => Padding(
              padding: const EdgeInsets.all(Sp.md),
              child: Text('Error: $e'),
            ),
            data: (list) {
              if (list.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.all(Sp.xl),
                  child: Center(
                    child: Column(
                      children: [
                        const Icon(Icons.local_offer_outlined,
                            size: 64, color: AppColors.divider),
                        const SizedBox(height: Sp.md),
                        Text(
                          lang == 'fr'
                              ? 'Aucune offre pour le moment.\nRevenez bientôt !'
                              : 'No offers at the moment.\nCheck back soon!',
                          textAlign: TextAlign.center,
                          style: AppTextStyles.bodySecondary,
                        ),
                      ],
                    ),
                  ),
                );
              }
              return GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(
                    Sp.md, Sp.sm, Sp.md, Sp.xl),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: 0.58,
                ),
                itemCount: list.length,
                itemBuilder: (_, i) => ProductCard(product: list[i]),
              );
            },
          ),
        ],
      ),
    );
  }
}
