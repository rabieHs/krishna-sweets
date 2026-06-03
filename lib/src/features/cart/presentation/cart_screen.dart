import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/localization/locale_controller.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/models/cart_item.dart';
import '../../../shared/services/cart_service.dart';

class CartScreen extends ConsumerWidget {
  const CartScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(cartProvider);
    final lang = ref.watch(localeProvider).languageCode;
    final subtotal = items.fold<double>(0, (sum, i) => sum + i.lineTotal);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text(lang == 'fr' ? 'Panier' : 'Cart'),
        actions: [
          if (items.isNotEmpty)
            TextButton(
              onPressed: () => _confirmClear(context, ref, lang),
              child: Text(
                lang == 'fr' ? 'Vider' : 'Clear all',
                style: const TextStyle(color: Colors.white),
              ),
            ),
        ],
      ),
      body: items.isEmpty
          ? _EmptyCart(lang: lang)
          : Column(
              children: [
                Expanded(
                  child: ListView.separated(
                    padding: const EdgeInsets.all(Sp.md),
                    itemCount: items.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 10),
                    itemBuilder: (_, i) =>
                        _CartRow(item: items[i], lang: lang),
                  ),
                ),
                _OrderSummary(subtotal: subtotal, lang: lang),
              ],
            ),
    );
  }

  Future<void> _confirmClear(
    BuildContext context,
    WidgetRef ref,
    String lang,
  ) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Rd.lg)),
        title: Text(lang == 'fr' ? 'Vider le panier ?' : 'Clear cart?'),
        content: Text(
          lang == 'fr'
              ? 'Tous les articles seront supprimés.'
              : 'All items will be removed.',
          style: AppTextStyles.bodySecondary,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text(lang == 'fr' ? 'Annuler' : 'Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.error,
            ),
            child: Text(lang == 'fr' ? 'Vider' : 'Clear'),
          ),
        ],
      ),
    );
    if (ok == true) {
      await ref.read(cartProvider.notifier).clear();
    }
  }
}

// ─── Empty state ──────────────────────────────────────────────────────────
class _EmptyCart extends StatelessWidget {
  const _EmptyCart({required this.lang});
  final String lang;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(Sp.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 100,
              height: 100,
              decoration: const BoxDecoration(
                color: AppColors.cream,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.shopping_bag_outlined,
                size: 48,
                color: AppColors.navy,
              ),
            ),
            const SizedBox(height: Sp.lg),
            Text(
              lang == 'fr' ? 'Votre panier est vide' : 'Your cart is empty',
              style: AppTextStyles.titleLg,
            ),
            const SizedBox(height: Sp.sm),
            Text(
              lang == 'fr'
                  ? 'Ajoutez des produits pour commencer'
                  : 'Add some products to get started',
              style: AppTextStyles.bodySecondary,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: Sp.xl),
            ElevatedButton(
              onPressed: () => Navigator.of(context).maybePop(),
              child: Text(
                lang == 'fr' ? 'Continuer mes achats' : 'Continue shopping',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Cart row ─────────────────────────────────────────────────────────────
class _CartRow extends ConsumerWidget {
  const _CartRow({required this.item, required this.lang});
  final CartItem item;
  final String lang;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Dismissible(
      key: ValueKey(item.lineKey),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: Sp.md),
        decoration: BoxDecoration(
          color: AppColors.error,
          borderRadius: BorderRadius.circular(Rd.md),
        ),
        child: const Icon(Icons.delete_outline_rounded,
            color: Colors.white, size: 28),
      ),
      onDismissed: (_) =>
          ref.read(cartProvider.notifier).remove(item.lineKey),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(Rd.md),
          boxShadow: AppShadows.card,
        ),
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            // Thumbnail
            ClipRRect(
              borderRadius: BorderRadius.circular(Rd.sm),
              child: SizedBox(
                width: 76,
                height: 76,
                child: item.image.isNotEmpty
                    ? CachedNetworkImage(
                        imageUrl: item.image,
                        fit: BoxFit.cover,
                        errorWidget: (_, __, ___) => _Placeholder(),
                      )
                    : _Placeholder(),
              ),
            ),
            const SizedBox(width: 12),

            // Info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.displayName(lang),
                    style: AppTextStyles.titleSm,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '€ ${item.price.toStringAsFixed(2)} / unit',
                    style: AppTextStyles.caption,
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      _QtyChip(
                        onMinus: () => ref
                            .read(cartProvider.notifier)
                            .setQuantity(item.lineKey, item.quantity - 1),
                        onPlus: () => ref
                            .read(cartProvider.notifier)
                            .setQuantity(item.lineKey, item.quantity + 1),
                        qty: item.quantity,
                      ),
                      const Spacer(),
                      Text(
                        '€ ${item.lineTotal.toStringAsFixed(2)}',
                        style: AppTextStyles.price,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Placeholder extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.cream,
      child: const Icon(Icons.cake_outlined, color: AppColors.navy),
    );
  }
}

class _QtyChip extends StatelessWidget {
  const _QtyChip({
    required this.onMinus,
    required this.onPlus,
    required this.qty,
  });

  final VoidCallback onMinus;
  final VoidCallback onPlus;
  final int qty;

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
          _Btn(icon: Icons.remove_rounded, onTap: onMinus),
          SizedBox(
            width: 28,
            child: Text(
              '$qty',
              textAlign: TextAlign.center,
              style: AppTextStyles.titleSm,
            ),
          ),
          _Btn(icon: Icons.add_rounded, onTap: onPlus),
        ],
      ),
    );
  }
}

class _Btn extends StatelessWidget {
  const _Btn({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        child: Icon(icon, size: 16, color: AppColors.navy),
      ),
    );
  }
}

// ─── Order summary ────────────────────────────────────────────────────────
class _OrderSummary extends StatelessWidget {
  const _OrderSummary({required this.subtotal, required this.lang});
  final double subtotal;
  final String lang;

  @override
  Widget build(BuildContext context) {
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
        Sp.md,
        Sp.md,
        MediaQuery.of(context).padding.bottom + Sp.sm,
      ),
      child: Column(
        children: [
          Row(
            children: [
              Text(
                lang == 'fr' ? 'Sous-total' : 'Subtotal',
                style: AppTextStyles.bodySecondary,
              ),
              const Spacer(),
              Text(
                '€ ${subtotal.toStringAsFixed(2)}',
                style: AppTextStyles.priceLg,
              ),
            ],
          ),
          const SizedBox(height: Sp.md),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              onPressed: () => context.push('/checkout'),
              child: Text(
                lang == 'fr' ? 'Passer la commande' : 'Proceed to checkout',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
