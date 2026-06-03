import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/localization/locale_controller.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/models/category.dart';
import '../../../shared/services/catalog_service.dart';

class ShopScreen extends ConsumerWidget {
  const ShopScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categories = ref.watch(categoriesStreamProvider);
    final lang = ref.watch(localeProvider).languageCode;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(lang == 'fr' ? 'Boutique' : 'Shop'),
        actions: [
          IconButton(
            icon: const Icon(Icons.search_rounded),
            onPressed: () => context.push('/search'),
          ),
        ],
      ),
      body: categories.when(
        loading: () => const Center(
            child: CircularProgressIndicator(strokeWidth: 2)),
        error: (e, _) => _FallbackGrid(lang: lang),
        data: (cats) {
          if (cats.isEmpty) return _FallbackGrid(lang: lang);
          return _CategoryGrid(cats: cats, lang: lang);
        },
      ),
    );
  }
}

class _CategoryGrid extends StatelessWidget {
  const _CategoryGrid({required this.cats, required this.lang});
  final List<ProductCategory> cats;
  final String lang;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      padding: const EdgeInsets.all(Sp.md),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 0.85,
      ),
      itemCount: cats.length,
      itemBuilder: (_, i) => _CategoryCard(cat: cats[i], lang: lang),
    );
  }
}

class _CategoryCard extends StatelessWidget {
  const _CategoryCard({required this.cat, required this.lang});
  final ProductCategory cat;
  final String lang;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => context.push('/category/${cat.id}'),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(Rd.lg),
          boxShadow: AppShadows.card,
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Background image
            if (cat.imageUrl != null && cat.imageUrl!.isNotEmpty)
              CachedNetworkImage(
                imageUrl: cat.imageUrl!,
                fit: BoxFit.cover,
                errorWidget: (_, __, ___) => _imagePlaceholder(),
              )
            else
              _imagePlaceholder(),

            // Dark gradient overlay
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.transparent,
                    Colors.black.withAlpha(180),
                  ],
                  stops: const [0.4, 1.0],
                ),
              ),
            ),

            // Label at bottom
            Positioned(
              left: 12,
              right: 12,
              bottom: 14,
              child: Text(
                cat.localizedName(lang),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  shadows: [
                    Shadow(
                      color: Colors.black54,
                      blurRadius: 4,
                      offset: Offset(0, 1),
                    ),
                  ],
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _imagePlaceholder() => Container(
        color: AppColors.cream,
        child: const Center(
          child: Icon(Icons.cake_outlined, size: 56, color: AppColors.navy),
        ),
      );
}

// Fallback when Firestore is empty
class _FallbackGrid extends StatelessWidget {
  const _FallbackGrid({required this.lang});
  final String lang;

  static const _placeholders = [
    ('sweets', 'Traditional Sweets', 'Douceurs traditionnelles',
        Icons.cake_outlined),
    ('snacks', 'Savory Snacks', 'Snacks salés', Icons.lunch_dining_outlined),
    ('festive', 'Festive Specials', 'Spécialités de fête',
        Icons.celebration_outlined),
  ];

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      padding: const EdgeInsets.all(Sp.md),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 0.85,
      ),
      itemCount: _placeholders.length,
      itemBuilder: (_, i) {
        final (id, en, fr, icon) = _placeholders[i];
        return GestureDetector(
          onTap: () => context.push('/category/$id'),
          child: Container(
            decoration: BoxDecoration(
              color: AppColors.navy,
              borderRadius: BorderRadius.circular(Rd.lg),
              boxShadow: AppShadows.card,
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 52, color: AppColors.lime),
                const SizedBox(height: 12),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Text(
                    lang == 'fr' ? fr : en,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
