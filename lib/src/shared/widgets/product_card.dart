import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/localization/locale_controller.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../models/product.dart';
import '../services/cart_service.dart';
import '../services/wishlist_service.dart';

class ProductCard extends ConsumerWidget {
  const ProductCard({super.key, required this.product, this.width});

  final Product product;
  final double? width;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lang = ref.watch(localeProvider).languageCode;
    final isFavorite = ref.watch(wishlistProvider).contains(product.id);

    return GestureDetector(
      onTap: () => context.push('/product/${product.id}'),
      child: Container(
        width: width,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(Rd.md),
          boxShadow: AppShadows.card,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _ImageSection(
              product: product,
              isFavorite: isFavorite,
              onFavorite: () =>
                  ref.read(wishlistProvider.notifier).toggle(product.id),
            ),
            _InfoSection(product: product, lang: lang, ref: ref),
          ],
        ),
      ),
    );
  }
}

class _ImageSection extends StatelessWidget {
  const _ImageSection({
    required this.product,
    required this.isFavorite,
    required this.onFavorite,
  });

  final Product product;
  final bool isFavorite;
  final VoidCallback onFavorite;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1,
      child: Stack(
        children: [
          // Image
          ClipRRect(
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(Rd.md),
            ),
            child: SizedBox.expand(
              child: product.mainImage.isNotEmpty
                  ? CachedNetworkImage(
                      imageUrl: product.mainImage,
                      fit: BoxFit.cover,
                      placeholder: (_, _) => _Placeholder(),
                      errorWidget: (_, _, _) => _Placeholder(),
                    )
                  : _Placeholder(),
            ),
          ),

          // Out of stock dim overlay
          if (!product.inStock)
            ClipRRect(
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(Rd.md),
              ),
              child: Container(color: Colors.black38),
            ),

          // Badges (top-left stack)
          Positioned(
            top: 8,
            left: 8,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (!product.inStock) _Badge.outOfStock(),
                if (product.isFestive && product.inStock) _Badge.festive(),
                if (product.isBestseller && !product.isFestive && product.inStock)
                  _Badge.bestseller(),
                if (product.isNewArrival &&
                    !product.isBestseller &&
                    !product.isFestive &&
                    product.inStock)
                  _Badge.newArrival(),
              ],
            ),
          ),

          // Wishlist button (top-right)
          Positioned(
            top: 6,
            right: 6,
            child: _WishlistButton(
              isFavorite: isFavorite,
              onTap: onFavorite,
            ),
          ),
        ],
      ),
    );
  }
}

class _Placeholder extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.cream,
      child: const Center(
        child: Icon(Icons.cake_outlined, size: 40, color: AppColors.navy),
      ),
    );
  }
}

class _WishlistButton extends StatelessWidget {
  const _WishlistButton({required this.isFavorite, required this.onTap});
  final bool isFavorite;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: Colors.white.withAlpha(230),
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha(20),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Icon(
          isFavorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
          color: isFavorite ? AppColors.rose : AppColors.textSecondary,
          size: 16,
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({
    required this.label,
    required this.backgroundColor,
    required this.textColor,
    this.icon,
  });

  final String label;
  final Color backgroundColor;
  final Color textColor;
  final IconData? icon;

  factory _Badge.newArrival() => const _Badge(
        label: 'NEW',
        backgroundColor: AppColors.lime,
        textColor: AppColors.navy,
      );

  factory _Badge.bestseller() => const _Badge(
        label: 'TOP',
        backgroundColor: AppColors.gold,
        textColor: Colors.white,
        icon: Icons.star_rounded,
      );

  factory _Badge.festive() => const _Badge(
        label: 'FESTIVE',
        backgroundColor: AppColors.rose,
        textColor: Colors.white,
        icon: Icons.celebration_rounded,
      );

  factory _Badge.outOfStock() => const _Badge(
        label: 'SOLD OUT',
        backgroundColor: Color(0xFF555555),
        textColor: Colors.white,
      );

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(Rd.full),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 10, color: textColor),
            const SizedBox(width: 3),
          ],
          Text(
            label,
            style: AppTextStyles.badge.copyWith(color: textColor),
          ),
        ],
      ),
    );
  }
}

class _InfoSection extends StatelessWidget {
  const _InfoSection({
    required this.product,
    required this.lang,
    required this.ref,
  });

  final Product product;
  final String lang;
  final WidgetRef ref;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            product.localizedName(lang),
            style: AppTextStyles.titleSm,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          if (product.rating > 0) ...[
            const SizedBox(height: 3),
            Row(
              children: [
                const Icon(Icons.star_rounded,
                    size: 12, color: AppColors.gold),
                const SizedBox(width: 2),
                Text(
                  product.rating.toStringAsFixed(1),
                  style: AppTextStyles.caption,
                ),
                const SizedBox(width: 2),
                Text(
                  '(${product.reviewCount})',
                  style: AppTextStyles.caption,
                ),
              ],
            ),
          ],
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                '€ ${product.displayPrice.toStringAsFixed(2)}',
                style: AppTextStyles.price,
              ),
              const SizedBox(width: 4),
              Text(
                product.isWeight ? '/ kg' : '/ pcs',
                style: AppTextStyles.caption,
              ),
              const Spacer(),
              // For weight-sold products, the user must pick a tier on the
              // detail page — sending them there is the right UX.
              if (product.inStock && !product.isWeight)
                _AddButton(
                  onTap: () async {
                    await ref.read(cartProvider.notifier).add(product);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                              '${product.localizedName(lang)} added to cart'),
                          duration: const Duration(milliseconds: 1200),
                        ),
                      );
                    }
                  },
                )
              else if (product.inStock && product.isWeight)
                _ChooseWeightChip(),
            ],
          ),
        ],
      ),
    );
  }
}

class _AddButton extends StatelessWidget {
  const _AddButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          color: AppColors.gold,
          borderRadius: BorderRadius.circular(Rd.sm),
        ),
        child: const Icon(Icons.add_rounded, color: Colors.white, size: 20),
      ),
    );
  }
}

/// Shown on weight-sold product cards instead of the quick-add button.
/// Tapping the card navigates to the product detail page where the user
/// chooses a weight tier — we can't add directly without that choice.
class _ChooseWeightChip extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        color: AppColors.goldPale,
        borderRadius: BorderRadius.circular(Rd.sm),
        border: Border.all(color: AppColors.gold, width: 1.5),
      ),
      child: const Icon(
        Icons.scale_outlined,
        color: AppColors.goldDark,
        size: 18,
      ),
    );
  }
}
