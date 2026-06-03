import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/localization/locale_controller.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/models/product.dart';
import '../../../shared/services/cart_service.dart';
import '../../../shared/services/catalog_service.dart';
import '../../../shared/services/wishlist_service.dart';
import '../../../shared/widgets/product_card.dart';

final _productProvider =
    FutureProvider.family<Product?, String>((ref, id) async {
  return ref.watch(catalogServiceProvider).getProduct(id);
});

/// Related products keyed by (currentProductId, nameEn, nameFr) so
/// re-rendering the same product hits the cache.
final _relatedProvider = FutureProvider.family<
    List<Product>, ({String productId, String nameEn, String nameFr})>(
  (ref, key) async {
    return ref.watch(catalogServiceProvider).getRelated(
          currentProductId: key.productId,
          currentNameEn: key.nameEn,
          currentNameFr: key.nameFr,
        );
  },
);

class ProductDetailScreen extends ConsumerStatefulWidget {
  const ProductDetailScreen({super.key, required this.productId});
  final String productId;

  @override
  ConsumerState<ProductDetailScreen> createState() => _State();
}

class _State extends ConsumerState<ProductDetailScreen> {
  int _qty = 1;
  final _pageController = PageController();
  int _imageIdx = 0;

  /// Tracked here so it survives rebuilds. Initialized lazily once the
  /// product loads.
  WeightTier? _selectedWeight;

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(_productProvider(widget.productId));
    final lang = ref.watch(localeProvider).languageCode;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: async.when(
        loading: () => const Center(
            child: CircularProgressIndicator(strokeWidth: 2)),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (p) {
          if (p == null) {
            return const Center(child: Text('Product not found'));
          }
          // Seed default weight selection on first build.
          if (p.isWeight && _selectedWeight == null) {
            _selectedWeight = p.defaultWeight;
          }
          return _ProductBody(
            product: p,
            lang: lang,
            qty: _qty,
            imageIdx: _imageIdx,
            pageController: _pageController,
            selectedWeight: _selectedWeight,
            onWeightChanged: (t) => setState(() => _selectedWeight = t),
            onQtyChanged: (v) => setState(() => _qty = v),
            onImageChanged: (i) {
              setState(() => _imageIdx = i);
              _pageController.animateToPage(
                i,
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeInOut,
              );
            },
            ref: ref,
          );
        },
      ),
    );
  }
}

class _ProductBody extends StatelessWidget {
  const _ProductBody({
    required this.product,
    required this.lang,
    required this.qty,
    required this.imageIdx,
    required this.pageController,
    required this.selectedWeight,
    required this.onWeightChanged,
    required this.onQtyChanged,
    required this.onImageChanged,
    required this.ref,
  });

  final Product product;
  final String lang;
  final int qty;
  final int imageIdx;
  final PageController pageController;
  final WeightTier? selectedWeight;
  final ValueChanged<WeightTier> onWeightChanged;
  final ValueChanged<int> onQtyChanged;
  final ValueChanged<int> onImageChanged;
  final WidgetRef ref;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Expanded(
          child: CustomScrollView(
            slivers: [
              _GallerySliverAppBar(
                product: product,
                imageIdx: imageIdx,
                pageController: pageController,
                onImageChanged: onImageChanged,
                ref: ref,
              ),
              SliverToBoxAdapter(
                child: _DetailBody(
                  product: product,
                  lang: lang,
                  qty: qty,
                  selectedWeight: selectedWeight,
                  onWeightChanged: onWeightChanged,
                  onQtyChanged: onQtyChanged,
                ),
              ),
            ],
          ),
        ),

        // Sticky bottom CTA
        _StickyBar(
          product: product,
          lang: lang,
          qty: qty,
          selectedWeight: selectedWeight,
          ref: ref,
        ),
      ],
    );
  }
}

// ─── Gallery SliverAppBar ─────────────────────────────────────────────────
class _GallerySliverAppBar extends StatelessWidget {
  const _GallerySliverAppBar({
    required this.product,
    required this.imageIdx,
    required this.pageController,
    required this.onImageChanged,
    required this.ref,
  });

  final Product product;
  final int imageIdx;
  final PageController pageController;
  final ValueChanged<int> onImageChanged;
  final WidgetRef ref;

  @override
  Widget build(BuildContext context) {
    final isFavorite =
        ref.watch(wishlistProvider).contains(product.id);

    return SliverAppBar(
      expandedHeight: 340,
      pinned: true,
      backgroundColor: AppColors.gold,
      foregroundColor: Colors.white,
      actions: [
        GestureDetector(
          onTap: () =>
              ref.read(wishlistProvider.notifier).toggle(product.id),
          child: Container(
            margin: const EdgeInsets.only(right: 12),
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.black26,
              shape: BoxShape.circle,
            ),
            child: Icon(
              isFavorite
                  ? Icons.favorite_rounded
                  : Icons.favorite_border_rounded,
              color: isFavorite ? AppColors.rose : Colors.white,
              size: 20,
            ),
          ),
        ),
        GestureDetector(
          onTap: () => context.push('/cart'),
          child: Container(
            margin: const EdgeInsets.only(right: 16),
            padding: const EdgeInsets.all(8),
            decoration: const BoxDecoration(
              color: Colors.black26,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.shopping_bag_outlined,
              color: Colors.white,
              size: 20,
            ),
          ),
        ),
      ],
      flexibleSpace: FlexibleSpaceBar(
        background: _GalleryView(
          images: product.images,
          imageIdx: imageIdx,
          pageController: pageController,
          onChanged: onImageChanged,
        ),
      ),
    );
  }
}

class _GalleryView extends StatelessWidget {
  const _GalleryView({
    required this.images,
    required this.imageIdx,
    required this.pageController,
    required this.onChanged,
  });

  final List<String> images;
  final int imageIdx;
  final PageController pageController;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    if (images.isEmpty) {
      return Container(
        color: AppColors.cream,
        child: const Center(
          child: Icon(Icons.cake_outlined, size: 100, color: AppColors.navy),
        ),
      );
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        PageView.builder(
          controller: pageController,
          itemCount: images.length,
          onPageChanged: onChanged,
          itemBuilder: (_, i) => CachedNetworkImage(
            imageUrl: images[i],
            fit: BoxFit.cover,
            placeholder: (_, _) => Container(color: AppColors.cream),
            errorWidget: (_, _, _) => Container(
              color: AppColors.cream,
              child: const Icon(Icons.cake_outlined,
                  size: 80, color: AppColors.navy),
            ),
          ),
        ),

        // Page indicators
        if (images.length > 1)
          Positioned(
            bottom: 16,
            left: 0,
            right: 0,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                images.length,
                (i) => AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  width: i == imageIdx ? 18 : 6,
                  height: 6,
                  decoration: BoxDecoration(
                    color: i == imageIdx
                        ? AppColors.lime
                        : Colors.white54,
                    borderRadius: BorderRadius.circular(Rd.full),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

// ─── Detail body ──────────────────────────────────────────────────────────
class _DetailBody extends ConsumerWidget {
  const _DetailBody({
    required this.product,
    required this.lang,
    required this.qty,
    required this.selectedWeight,
    required this.onWeightChanged,
    required this.onQtyChanged,
  });

  final Product product;
  final String lang;
  final int qty;
  final WeightTier? selectedWeight;
  final ValueChanged<WeightTier> onWeightChanged;
  final ValueChanged<int> onQtyChanged;

  /// Live unit price — depends on selected weight when sold by weight,
  /// otherwise the flat product price.
  double get _unitPrice {
    if (product.isWeight && selectedWeight != null) {
      return product.weightPrices[selectedWeight!] ?? product.price;
    }
    return product.price;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Padding(
      padding: const EdgeInsets.all(Sp.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Name + badges row
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  product.localizedName(lang),
                  style: AppTextStyles.displayMd,
                ),
              ),
              const SizedBox(width: 8),
              _StockBadge(inStock: product.inStock),
            ],
          ),
          const SizedBox(height: 8),

          // Price + rating row
          Row(
            children: [
              Text(
                '€ ${_unitPrice.toStringAsFixed(2)}',
                style: AppTextStyles.priceLg,
              ),
              const SizedBox(width: 6),
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  product.isWeight && selectedWeight != null
                      ? '/ ${selectedWeight!.label}'
                      : '/ pcs',
                  style: AppTextStyles.caption,
                ),
              ),
              const Spacer(),
              if (product.rating > 0)
                Row(
                  children: [
                    const Icon(Icons.star_rounded,
                        size: 16, color: AppColors.gold),
                    const SizedBox(width: 3),
                    Text(
                      '${product.rating.toStringAsFixed(1)} (${product.reviewCount})',
                      style: AppTextStyles.caption,
                    ),
                  ],
                ),
            ],
          ),

          // Category badges
          if (product.isBestseller ||
              product.isNewArrival ||
              product.isFestive) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              children: [
                if (product.isBestseller)
                  _TagPill(
                    label: lang == 'fr' ? 'Meilleure vente' : 'Bestseller',
                    color: AppColors.gold,
                    textColor: Colors.white,
                    icon: Icons.star_rounded,
                  ),
                if (product.isNewArrival)
                  _TagPill(
                    label: lang == 'fr' ? 'Nouveauté' : 'New Arrival',
                    color: AppColors.lime,
                    textColor: AppColors.navy,
                  ),
                if (product.isFestive)
                  _TagPill(
                    label: lang == 'fr' ? 'Festif' : 'Festive',
                    color: AppColors.rose,
                    textColor: Colors.white,
                    icon: Icons.celebration_rounded,
                  ),
              ],
            ),
          ],

          const SizedBox(height: Sp.lg),
          const Divider(),
          const SizedBox(height: Sp.md),

          // Description
          Text(
            lang == 'fr' ? 'Description' : 'Description',
            style: AppTextStyles.titleMd,
          ),
          const SizedBox(height: Sp.sm),
          Text(
            product.localizedDesc(lang).isNotEmpty
                ? product.localizedDesc(lang)
                : (lang == 'fr' ? 'Aucune description.' : 'No description.'),
            style: AppTextStyles.bodySecondary,
          ),

          // Weight selector (only when the product is sold by weight)
          if (product.isWeight && product.availableWeights.isNotEmpty) ...[
            const SizedBox(height: Sp.lg),
            const Divider(),
            const SizedBox(height: Sp.md),
            Text(
              lang == 'fr' ? 'Poids' : 'Weight',
              style: AppTextStyles.titleMd,
            ),
            const SizedBox(height: Sp.sm),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final t in product.availableWeights)
                  _WeightChip(
                    tier: t,
                    price: product.weightPrices[t]!,
                    selected: selectedWeight == t,
                    onTap: () => onWeightChanged(t),
                  ),
              ],
            ),
          ],

          const SizedBox(height: Sp.lg),
          const Divider(),
          const SizedBox(height: Sp.md),

          // Quantity selector
          Row(
            children: [
              Text(
                lang == 'fr' ? 'Quantité' : 'Quantity',
                style: AppTextStyles.titleMd,
              ),
              const Spacer(),
              _QtyStepper(
                value: qty,
                onChanged: onQtyChanged,
                enabled: product.inStock,
              ),
            ],
          ),

          const SizedBox(height: Sp.md),

          // Reviews button
          if (product.reviewCount > 0) ...[
            const Divider(),
            const SizedBox(height: Sp.sm),
            GestureDetector(
              onTap: () =>
                  context.push('/product/${product.id}/reviews'),
              child: Row(
                children: [
                  const Icon(Icons.rate_review_outlined,
                      size: 20, color: AppColors.navy),
                  const SizedBox(width: 8),
                  Text(
                    lang == 'fr'
                        ? 'Voir les ${product.reviewCount} avis'
                        : 'See ${product.reviewCount} reviews',
                    style: AppTextStyles.titleSm.copyWith(
                        color: AppColors.navy),
                  ),
                  const Spacer(),
                  const Icon(Icons.chevron_right_rounded,
                      color: AppColors.navy),
                ],
              ),
            ),
          ],

          // Related products
          const SizedBox(height: Sp.lg),
          const Divider(),
          const SizedBox(height: Sp.md),
          _RelatedProducts(
            currentProductId: product.id,
            nameEn: product.nameEn,
            nameFr: product.nameFr,
            lang: lang,
          ),

          const SizedBox(height: Sp.xl),
        ],
      ),
    );
  }
}

// ─── Related products section ────────────────────────────────────────────
class _RelatedProducts extends ConsumerWidget {
  const _RelatedProducts({
    required this.currentProductId,
    required this.nameEn,
    required this.nameFr,
    required this.lang,
  });

  final String currentProductId;
  final String nameEn;
  final String nameFr;
  final String lang;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(_relatedProvider(
      (productId: currentProductId, nameEn: nameEn, nameFr: nameFr),
    ));

    return async.when(
      loading: () => const SizedBox(
        height: 240,
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      ),
      error: (_, _) => const SizedBox.shrink(),
      data: (items) {
        if (items.isEmpty) return const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              lang == 'fr' ? 'Vous aimerez aussi' : 'You might also like',
              style: AppTextStyles.titleMd,
            ),
            const SizedBox(height: Sp.sm),
            // Horizontal scroller with the same card used elsewhere.
            // Padding the right edge so the last card doesn't slam into it.
            SizedBox(
              height: 270,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: EdgeInsets.zero,
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(width: 12),
                itemBuilder: (_, i) =>
                    ProductCard(product: items[i], width: 175),
              ),
            ),
          ],
        );
      },
    );
  }
}

// ─── Sticky bottom bar ────────────────────────────────────────────────────
class _StickyBar extends StatelessWidget {
  const _StickyBar({
    required this.product,
    required this.lang,
    required this.qty,
    required this.selectedWeight,
    required this.ref,
  });

  final Product product;
  final String lang;
  final int qty;
  final WeightTier? selectedWeight;
  final WidgetRef ref;

  double get _unitPrice {
    if (product.isWeight && selectedWeight != null) {
      return product.weightPrices[selectedWeight!] ?? product.price;
    }
    return product.price;
  }

  @override
  Widget build(BuildContext context) {
    final total = (_unitPrice * qty).toStringAsFixed(2);
    final label = lang == 'fr'
        ? 'Ajouter au panier — € $total'
        : 'Add to cart — € $total';
    final canAdd = product.inStock &&
        (!product.isWeight || selectedWeight != null);

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppColors.divider)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(12),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      padding: EdgeInsets.fromLTRB(
        Sp.md,
        Sp.sm,
        Sp.md,
        MediaQuery.of(context).padding.bottom + Sp.sm,
      ),
      child: SizedBox(
        height: 52,
        child: ElevatedButton.icon(
          icon: const Icon(Icons.add_shopping_cart_rounded, size: 20),
          label: Text(label),
          onPressed: canAdd
              ? () async {
                  await ref.read(cartProvider.notifier).add(
                        product,
                        qty: qty,
                        tier: product.isWeight ? selectedWeight : null,
                      );
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(lang == 'fr'
                            ? 'Ajouté au panier'
                            : 'Added to cart'),
                        action: SnackBarAction(
                          label: lang == 'fr' ? 'Voir' : 'View',
                          onPressed: () => context.push('/cart'),
                        ),
                      ),
                    );
                  }
                }
              : null,
          style: ElevatedButton.styleFrom(
            backgroundColor:
                canAdd ? AppColors.gold : AppColors.textSecondary,
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(52),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(Rd.md),
            ),
          ),
        ),
      ),
    );
  }
}

// ─── Weight chip ────────────────────────────────────────────────────────
class _WeightChip extends StatelessWidget {
  const _WeightChip({
    required this.tier,
    required this.price,
    required this.selected,
    required this.onTap,
  });

  final WeightTier tier;
  final double price;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: selected ? AppColors.gold : Colors.white,
          borderRadius: BorderRadius.circular(Rd.md),
          border: Border.all(
            color: selected ? AppColors.gold : AppColors.divider,
            width: selected ? 2 : 1,
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              tier.label,
              style: TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 13,
                color: selected ? Colors.white : AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              '€ ${price.toStringAsFixed(2)}',
              style: TextStyle(
                fontSize: 11,
                color: selected
                    ? Colors.white.withAlpha(220)
                    : AppColors.textSecondary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Helpers ─────────────────────────────────────────────────────────────
class _StockBadge extends StatelessWidget {
  const _StockBadge({required this.inStock});
  final bool inStock;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: inStock ? AppColors.lime : AppColors.divider,
        borderRadius: BorderRadius.circular(Rd.full),
      ),
      child: Text(
        inStock ? 'In stock' : 'Sold out',
        style: AppTextStyles.badge.copyWith(
          color: inStock ? AppColors.navy : AppColors.textSecondary,
          fontSize: 11,
        ),
      ),
    );
  }
}

class _TagPill extends StatelessWidget {
  const _TagPill({
    required this.label,
    required this.color,
    required this.textColor,
    this.icon,
  });

  final String label;
  final Color color;
  final Color textColor;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(Rd.full),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: textColor),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: AppTextStyles.badge.copyWith(
              color: textColor,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}

class _QtyStepper extends StatelessWidget {
  const _QtyStepper({
    required this.value,
    required this.onChanged,
    this.enabled = true,
  });

  final int value;
  final ValueChanged<int> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.divider),
        borderRadius: BorderRadius.circular(Rd.sm),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _StepBtn(
            icon: Icons.remove_rounded,
            onPressed: enabled && value > 1
                ? () => onChanged(value - 1)
                : null,
          ),
          SizedBox(
            width: 32,
            child: Text(
              '$value',
              textAlign: TextAlign.center,
              style: AppTextStyles.titleMd,
            ),
          ),
          _StepBtn(
            icon: Icons.add_rounded,
            onPressed: enabled ? () => onChanged(value + 1) : null,
          ),
        ],
      ),
    );
  }
}

class _StepBtn extends StatelessWidget {
  const _StepBtn({required this.icon, this.onPressed});
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: onPressed,
      icon: Icon(icon, size: 18),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      constraints: const BoxConstraints(),
      color: onPressed != null ? AppColors.navy : AppColors.textSecondary,
    );
  }
}
