import 'package:cached_network_image/cached_network_image.dart';
import 'package:carousel_slider/carousel_slider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/localization/locale_controller.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/models/banner.dart';
import '../../../shared/models/product.dart';
import '../../../shared/services/banner_service.dart';
import '../../../shared/services/cart_service.dart';
import '../../../shared/services/catalog_service.dart';
import '../../../shared/widgets/product_card.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(localeProvider).languageCode;
    final bestsellers = ref.watch(bestsellersStreamProvider);
    final newArrivals = ref.watch(newArrivalsStreamProvider);
    final cartCount = ref.watch(cartProvider.select(
      (items) => items.fold<int>(0, (sum, i) => sum + i.quantity),
    ));

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: _HomeAppBar(cartCount: cartCount, lang: lang),
      body: ListView(
        padding: EdgeInsets.zero,
        children: [
          // Search bar
          Padding(
            padding: const EdgeInsets.fromLTRB(Sp.md, Sp.md, Sp.md, 0),
            child: _SearchBar(lang: lang),
          ),
          const SizedBox(height: Sp.md),

          // Banner carousel
          _BannerCarousel(lang: lang),
          const SizedBox(height: Sp.lg),

          // Categories
          _SectionHeader(
            title: lang == 'fr' ? 'Catégories' : 'Categories',
            padding: const EdgeInsets.symmetric(horizontal: Sp.md),
          ),
          const SizedBox(height: Sp.sm),
          _CategoriesRow(lang: lang),
          const SizedBox(height: Sp.lg),

          // Bestsellers
          _SectionHeader(
            title: lang == 'fr' ? 'Meilleures ventes' : 'Bestsellers',
            trailing: lang == 'fr' ? 'Voir tout' : 'View all',
            onTrailing: () => context.push('/category/sweets'),
            padding: const EdgeInsets.symmetric(horizontal: Sp.md),
          ),
          const SizedBox(height: Sp.sm),
          _ProductRow(asyncList: bestsellers),
          const SizedBox(height: Sp.lg),

          // New arrivals
          _SectionHeader(
            title: lang == 'fr' ? 'Nouveautés' : 'New Arrivals',
            trailing: lang == 'fr' ? 'Voir tout' : 'View all',
            onTrailing: () => context.push('/shop'),
            padding: const EdgeInsets.symmetric(horizontal: Sp.md),
          ),
          const SizedBox(height: Sp.sm),
          _ProductRow(asyncList: newArrivals),
          const SizedBox(height: Sp.xl),
        ],
      ),
    );
  }
}

// ─── AppBar ───────────────────────────────────────────────────────────────
class _HomeAppBar extends StatelessWidget implements PreferredSizeWidget {
  const _HomeAppBar({required this.cartCount, required this.lang});
  final int cartCount;
  final String lang;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      title: Row(
        children: [
          Image.asset('assets/images/logo.png', height: 44),
          const SizedBox(width: 8),
          const Text(
            'Krishna',
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.3,
            ),
          ),
        ],
      ),
      actions: [
        IconButton(
          icon: const Icon(Icons.search_rounded),
          onPressed: () => context.push('/search'),
          tooltip: lang == 'fr' ? 'Rechercher' : 'Search',
        ),
        Padding(
          padding: const EdgeInsets.only(right: 4),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              IconButton(
                icon: const Icon(Icons.shopping_bag_outlined),
                onPressed: () => context.push('/cart'),
              ),
              if (cartCount > 0)
                Positioned(
                  right: 6,
                  top: 6,
                  child: Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      color: AppColors.navy,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 1.5),
                    ),
                    constraints:
                        const BoxConstraints(minWidth: 18, minHeight: 18),
                    child: Text(
                      '$cartCount',
                      textAlign: TextAlign.center,
                      style: AppTextStyles.badge.copyWith(
                        color: Colors.white,
                        fontSize: 9,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

// ─── Search bar ───────────────────────────────────────────────────────────
class _SearchBar extends StatelessWidget {
  const _SearchBar({required this.lang});
  final String lang;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => context.push('/search'),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(Rd.md),
          border: Border.all(color: AppColors.divider),
          boxShadow: AppShadows.card,
        ),
        child: Row(
          children: [
            const Icon(Icons.search_rounded,
                color: AppColors.textSecondary, size: 20),
            const SizedBox(width: 10),
            Text(
              lang == 'fr'
                  ? 'Rechercher un produit…'
                  : 'Search sweets & snacks…',
              style: AppTextStyles.bodySecondary,
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Banner carousel ──────────────────────────────────────────────────────
class _BannerCarousel extends ConsumerStatefulWidget {
  const _BannerCarousel({required this.lang});
  final String lang;

  @override
  ConsumerState<_BannerCarousel> createState() => _BannerCarouselState();
}

class _BannerCarouselState extends ConsumerState<_BannerCarousel> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(activeBannersStreamProvider);

    return async.when(
      loading: () => const _BannerSkeleton(),
      error: (_, _) => _FallbackBanner(lang: widget.lang),
      data: (banners) {
        if (banners.isEmpty) return _FallbackBanner(lang: widget.lang);

        // Single banner: no carousel, no slide, full width — just show it.
        if (banners.length == 1) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: Sp.md),
            child: SizedBox(
              height: 190,
              child: _BannerCard(banner: banners.first, lang: widget.lang),
            ),
          );
        }

        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Sp.md),
              child: CarouselSlider.builder(
                itemCount: banners.length,
                itemBuilder: (_, i, _) => SizedBox(
                  width: double.infinity,
                  child: _BannerCard(
                    banner: banners[i],
                    lang: widget.lang,
                  ),
                ),
                options: CarouselOptions(
                  height: 190,
                  viewportFraction: 1.0,
                  autoPlay: true,
                  autoPlayInterval: const Duration(seconds: 5),
                  autoPlayAnimationDuration:
                      const Duration(milliseconds: 600),
                  autoPlayCurve: Curves.easeInOutCubic,
                  enlargeCenterPage: false,
                  onPageChanged: (i, _) => setState(() => _index = i),
                ),
              ),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                banners.length,
                (i) => AnimatedContainer(
                  duration: const Duration(milliseconds: 250),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: i == _index ? 22 : 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: i == _index
                        ? AppColors.gold
                        : AppColors.divider,
                    borderRadius: BorderRadius.circular(Rd.full),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _BannerCard extends StatelessWidget {
  const _BannerCard({required this.banner, required this.lang});
  final HomeBanner banner;
  final String lang;

  @override
  Widget build(BuildContext context) {
    final title = banner.localizedTitle(lang);
    final subtitle = banner.localizedSubtitle(lang);
    final hasOverlay = title.isNotEmpty ||
        (subtitle != null && subtitle.isNotEmpty);

    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Rd.lg),
        boxShadow: AppShadows.raised,
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Image
          if (banner.imageUrl.isNotEmpty)
            CachedNetworkImage(
              imageUrl: banner.imageUrl,
              fit: BoxFit.cover,
              placeholder: (_, _) => Container(color: AppColors.cream),
              errorWidget: (_, _, _) =>
                  Container(color: AppColors.navy),
            )
          else
            Container(color: AppColors.navy),

          // Gradient overlay (only if there is text on top)
          if (hasOverlay)
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Colors.black.withAlpha(180),
                    Colors.black.withAlpha(70),
                    Colors.black.withAlpha(160),
                  ],
                ),
              ),
            ),

          // Content
          if (hasOverlay)
            Padding(
              padding: const EdgeInsets.all(Sp.lg),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (subtitle != null && subtitle.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: AppColors.gold,
                        borderRadius: BorderRadius.circular(Rd.full),
                      ),
                      child: Text(
                        subtitle.toUpperCase(),
                        style: AppTextStyles.badge.copyWith(
                          color: Colors.white,
                          fontSize: 10,
                        ),
                      ),
                    ),
                  if (subtitle != null && subtitle.isNotEmpty)
                    const SizedBox(height: 10),
                  if (title.isNotEmpty)
                    Text(
                      title,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        height: 1.2,
                        shadows: [
                          Shadow(
                              color: Colors.black54,
                              blurRadius: 6,
                              offset: Offset(0, 2)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _BannerSkeleton extends StatelessWidget {
  const _BannerSkeleton();

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 190,
      margin: const EdgeInsets.symmetric(horizontal: Sp.md),
      decoration: BoxDecoration(
        color: AppColors.cream,
        borderRadius: BorderRadius.circular(Rd.lg),
      ),
      child: const Center(
        child: CircularProgressIndicator(
          strokeWidth: 2,
          valueColor: AlwaysStoppedAnimation(AppColors.gold),
        ),
      ),
    );
  }
}

// Shown when the banners collection is empty (Rabie hasn't seeded yet
// or the Firestore index isn't created).
class _FallbackBanner extends StatelessWidget {
  const _FallbackBanner({required this.lang});
  final String lang;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 190,
      margin: const EdgeInsets.symmetric(horizontal: Sp.md),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Rd.lg),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.goldDark, AppColors.gold, AppColors.goldLight],
        ),
        boxShadow: AppShadows.raised,
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned(
            right: -30,
            top: -30,
            child: Container(
              width: 160,
              height: 160,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withAlpha(20),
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
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(Rd.full),
                  ),
                  child: Text(
                    lang == 'fr' ? 'QUALITÉ ET SAVEUR' : 'QUALITY & VALUE',
                    style: AppTextStyles.badge.copyWith(
                      color: AppColors.goldDark,
                      fontSize: 10,
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  lang == 'fr'
                      ? 'Krishna Sweets\n& Snacks'
                      : 'Krishna Sweets\n& Snacks',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    height: 1.2,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  lang == 'fr'
                      ? 'Savourez la tradition'
                      : 'Taste the tradition',
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Section header ───────────────────────────────────────────────────────
class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    this.trailing,
    this.onTrailing,
    this.padding,
  });

  final String title;
  final String? trailing;
  final VoidCallback? onTrailing;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: padding ?? EdgeInsets.zero,
      child: Row(
        children: [
          Expanded(
            child: Text(title, style: AppTextStyles.titleLg),
          ),
          if (trailing != null)
            GestureDetector(
              onTap: onTrailing,
              child: Row(
                children: [
                  Text(
                    trailing!,
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.goldDark,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 2),
                  const Icon(Icons.chevron_right_rounded,
                      size: 16, color: AppColors.goldDark),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

// ─── Categories row ───────────────────────────────────────────────────────
class _CategoriesRow extends ConsumerWidget {
  const _CategoriesRow({required this.lang});
  final String lang;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(categoriesStreamProvider);
    return SizedBox(
      height: 100,
      child: async.when(
        loading: () => const Center(
            child: CircularProgressIndicator(strokeWidth: 2)),
        error: (e, _) => Center(
          child: Text('$e', style: AppTextStyles.caption),
        ),
        data: (cats) {
          if (cats.isEmpty) {
            return Center(
              child: Text(
                lang == 'fr'
                    ? 'Aucune catégorie'
                    : 'No categories yet',
                style: AppTextStyles.bodySecondary,
              ),
            );
          }
          return ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: Sp.md),
            itemCount: cats.length,
            separatorBuilder: (_, _) => const SizedBox(width: 10),
            itemBuilder: (_, i) {
              final c = cats[i];
              return _CategoryChip(
                name: c.localizedName(lang),
                imageUrl: c.imageUrl,
                onTap: () => context.push('/category/${c.id}'),
              );
            },
          );
        },
      ),
    );
  }
}

class _CategoryChip extends StatelessWidget {
  const _CategoryChip({
    required this.name,
    required this.imageUrl,
    required this.onTap,
  });

  final String name;
  final String? imageUrl;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: SizedBox(
        width: 80,
        child: Column(
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.cream,
                border: Border.all(color: AppColors.gold, width: 1.5),
                boxShadow: AppShadows.card,
              ),
              clipBehavior: Clip.antiAlias,
              child: (imageUrl != null && imageUrl!.isNotEmpty)
                  ? CachedNetworkImage(
                      imageUrl: imageUrl!,
                      fit: BoxFit.cover,
                      errorWidget: (_, _, _) => const _CategoryIcon(),
                    )
                  : const _CategoryIcon(),
            ),
            const SizedBox(height: 6),
            Text(
              name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: AppTextStyles.caption.copyWith(
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryIcon extends StatelessWidget {
  const _CategoryIcon();

  @override
  Widget build(BuildContext context) {
    return const Icon(Icons.category_outlined,
        size: 28, color: AppColors.goldDark);
  }
}

// ─── Product row ──────────────────────────────────────────────────────────
class _ProductRow extends StatelessWidget {
  const _ProductRow({required this.asyncList});
  final AsyncValue<List<Product>> asyncList;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 270,
      child: asyncList.when(
        loading: () => const Center(
            child: CircularProgressIndicator(strokeWidth: 2)),
        error: (e, _) => _placeholder(),
        data: (items) {
          if (items.isEmpty) return _placeholder();
          return ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: Sp.md),
            itemCount: items.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (_, i) =>
                ProductCard(product: items[i], width: 175),
          );
        },
      ),
    );
  }

  Widget _placeholder() {
    return ListView.separated(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: Sp.md),
      itemCount: 3,
      separatorBuilder: (_, __) => const SizedBox(width: 12),
      itemBuilder: (_, __) => Container(
        width: 175,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(Rd.md),
          border: Border.all(color: AppColors.divider),
        ),
        child: const Center(
          child: Icon(Icons.image_outlined,
              size: 40, color: AppColors.textSecondary),
        ),
      ),
    );
  }
}
