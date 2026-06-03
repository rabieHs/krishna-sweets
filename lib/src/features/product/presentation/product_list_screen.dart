import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/localization/locale_controller.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/models/product.dart';
import '../../../shared/services/catalog_service.dart';
import '../../../shared/widgets/product_card.dart';

enum _Sort { newest, priceAsc, priceDesc, rating }

final _categoryProductsProvider =
    StreamProvider.family<List<Product>, String>((ref, categoryId) {
  return ref
      .watch(catalogServiceProvider)
      .watchProductsByCategory(categoryId);
});

class ProductListScreen extends ConsumerStatefulWidget {
  const ProductListScreen({super.key, required this.categoryId});
  final String categoryId;

  @override
  ConsumerState<ProductListScreen> createState() => _ProductListScreenState();
}

class _ProductListScreenState extends ConsumerState<ProductListScreen> {
  _Sort _sort = _Sort.newest;

  List<Product> _apply(List<Product> input) {
    final list = [...input];
    switch (_sort) {
      case _Sort.newest:
        list.sort((a, b) => b.createdAt.compareTo(a.createdAt));
      case _Sort.priceAsc:
        list.sort((a, b) => a.price.compareTo(b.price));
      case _Sort.priceDesc:
        list.sort((a, b) => b.price.compareTo(a.price));
      case _Sort.rating:
        list.sort((a, b) => b.rating.compareTo(a.rating));
    }
    return list;
  }

  String _sortLabel(String lang) {
    return switch (_sort) {
      _Sort.newest => lang == 'fr' ? 'Plus récents' : 'Newest',
      _Sort.priceAsc => lang == 'fr' ? 'Prix croissant' : 'Price: low → high',
      _Sort.priceDesc =>
        lang == 'fr' ? 'Prix décroissant' : 'Price: high → low',
      _Sort.rating => lang == 'fr' ? 'Mieux notés' : 'Top rated',
    };
  }

  @override
  Widget build(BuildContext context) {
    final products = ref.watch(_categoryProductsProvider(widget.categoryId));
    final lang = ref.watch(localeProvider).languageCode;
    final title = _headerFor(widget.categoryId, lang);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(title),
        actions: [
          IconButton(
            icon: const Icon(Icons.search_rounded),
            onPressed: () => context.push('/search'),
          ),
        ],
      ),
      body: products.when(
        loading: () => const Center(
            child: CircularProgressIndicator(strokeWidth: 2)),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (list) {
          if (list.isEmpty) {
            return _EmptyCategory(lang: lang);
          }
          final items = _apply(list);
          return Column(
            children: [
              // Sort + count bar
              _SortBar(
                count: items.length,
                sortLabel: _sortLabel(lang),
                lang: lang,
                onSortTap: () => _showSortSheet(context, lang),
              ),
              Expanded(
                child: GridView.builder(
                  padding: const EdgeInsets.fromLTRB(
                      Sp.md, Sp.sm, Sp.md, Sp.md),
                  gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 2,
                    crossAxisSpacing: 12,
                    mainAxisSpacing: 12,
                    childAspectRatio: 0.58,
                  ),
                  itemCount: items.length,
                  itemBuilder: (_, i) => ProductCard(product: items[i]),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showSortSheet(BuildContext context, String lang) {
    showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(Rd.xl)),
      ),
      builder: (_) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(Sp.md, Sp.md, Sp.md, Sp.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                lang == 'fr' ? 'Trier par' : 'Sort by',
                style: AppTextStyles.titleLg,
              ),
              const SizedBox(height: Sp.md),
              for (final s in _Sort.values)
                _SortOption(
                  label: _labelFor(s, lang),
                  selected: _sort == s,
                  onTap: () {
                    setState(() => _sort = s);
                    Navigator.pop(context);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  String _labelFor(_Sort s, String lang) => switch (s) {
        _Sort.newest =>
          lang == 'fr' ? 'Plus récents' : 'Newest first',
        _Sort.priceAsc =>
          lang == 'fr' ? 'Prix croissant' : 'Price: low to high',
        _Sort.priceDesc =>
          lang == 'fr' ? 'Prix décroissant' : 'Price: high to low',
        _Sort.rating => lang == 'fr' ? 'Mieux notés' : 'Top rated',
      };

  String _headerFor(String id, String lang) {
    return switch (id) {
      'sweets' => lang == 'fr' ? 'Douceurs' : 'Sweets',
      'snacks' => lang == 'fr' ? 'Snacks salés' : 'Snacks',
      'festive' => lang == 'fr' ? 'Spécialités de fête' : 'Festive',
      _ => lang == 'fr' ? 'Produits' : 'Products',
    };
  }
}

class _SortBar extends StatelessWidget {
  const _SortBar({
    required this.count,
    required this.sortLabel,
    required this.lang,
    required this.onSortTap,
  });

  final int count;
  final String sortLabel;
  final String lang;
  final VoidCallback onSortTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.symmetric(
          horizontal: Sp.md, vertical: Sp.sm),
      child: Row(
        children: [
          Text(
            '$count ${lang == 'fr' ? 'produits' : 'products'}',
            style: AppTextStyles.caption,
          ),
          const Spacer(),
          GestureDetector(
            onTap: onSortTap,
            child: Row(
              children: [
                const Icon(Icons.sort_rounded,
                    size: 18, color: AppColors.navy),
                const SizedBox(width: 4),
                Text(
                  sortLabel,
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.navy,
                    fontWeight: FontWeight.w600,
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

class _SortOption extends StatelessWidget {
  const _SortOption({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      contentPadding: EdgeInsets.zero,
      title: Text(
        label,
        style: AppTextStyles.body.copyWith(
          fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
          color: selected ? AppColors.navy : AppColors.textPrimary,
        ),
      ),
      trailing: selected
          ? const Icon(Icons.check_rounded, color: AppColors.navy)
          : null,
    );
  }
}

class _EmptyCategory extends StatelessWidget {
  const _EmptyCategory({required this.lang});
  final String lang;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(Sp.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.inventory_2_outlined,
                size: 72, color: AppColors.divider),
            const SizedBox(height: Sp.lg),
            Text(
              lang == 'fr'
                  ? 'Aucun produit dans cette catégorie'
                  : 'No products in this category yet',
              style: AppTextStyles.titleMd,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: Sp.sm),
            Text(
              lang == 'fr'
                  ? 'Revenez bientôt !'
                  : 'Check back soon!',
              style: AppTextStyles.bodySecondary,
            ),
          ],
        ),
      ),
    );
  }
}
