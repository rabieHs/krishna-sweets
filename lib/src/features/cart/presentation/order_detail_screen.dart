import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/models/delivery.dart';
import '../../../shared/models/order.dart';
import '../../../shared/services/delivery_config_service.dart';
import '../../../shared/services/order_service.dart';

final _orderStreamProvider =
    StreamProvider.family<AppOrder?, String>((ref, id) {
  return ref.watch(orderServiceProvider).watchOrder(id);
});

class OrderDetailScreen extends ConsumerWidget {
  const OrderDetailScreen({
    super.key,
    required this.orderId,
    this.justPlaced = false,
  });

  final String orderId;
  final bool justPlaced;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(_orderStreamProvider(orderId));
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text('Order #${orderId.substring(0, 6).toUpperCase()}'),
      ),
      body: async.when(
        loading: () => const Center(
            child: CircularProgressIndicator(strokeWidth: 2)),
        error: (e, _) => Center(child: Text('$e')),
        data: (o) {
          if (o == null) {
            return const Center(child: Text('Order not found'));
          }
          return ListView(
            padding: const EdgeInsets.all(Sp.md),
            children: [
              // Confirmation banner
              if (justPlaced) ...[
                _ConfirmationCard(),
                const SizedBox(height: Sp.md),
              ],

              // Status card
              _SectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Status', style: AppTextStyles.titleMd),
                    const SizedBox(height: Sp.md),
                    Row(
                      children: [
                        _StatusChip(
                          label: o.status.name,
                          color: _statusColor(o.status),
                        ),
                        const SizedBox(width: Sp.sm),
                        _StatusChip(
                          label: 'Payment: ${o.paymentStatus.name}',
                          color: _paymentColor(o.paymentStatus),
                        ),
                      ],
                    ),
                    const SizedBox(height: Sp.sm),
                    Text(
                      'Placed ${DateFormat('dd MMM yyyy, HH:mm').format(o.createdAt)}',
                      style: AppTextStyles.caption,
                    ),
                  ],
                ),
              ),

              const SizedBox(height: Sp.md),

              // Delivery address
              _SectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.location_on_outlined,
                            size: 18, color: AppColors.navy),
                        const SizedBox(width: 6),
                        Text('Delivery address', style: AppTextStyles.titleMd),
                      ],
                    ),
                    const SizedBox(height: Sp.sm),
                    Text(
                      o.address.fullName,
                      style: AppTextStyles.titleSm,
                    ),
                    Text(o.address.phone, style: AppTextStyles.bodySecondary),
                    Text(o.address.oneLine, style: AppTextStyles.bodySecondary),
                  ],
                ),
              ),

              const SizedBox(height: Sp.md),

              // Items
              _SectionCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.shopping_bag_outlined,
                            size: 18, color: AppColors.navy),
                        const SizedBox(width: 6),
                        Text('Items', style: AppTextStyles.titleMd),
                      ],
                    ),
                    const SizedBox(height: Sp.sm),
                    for (final i in o.items) ...[
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${i.quantity}× ${i.displayName('en')}',
                                style: AppTextStyles.body,
                              ),
                            ),
                            Text(
                              '€ ${i.lineTotal.toStringAsFixed(2)}',
                              style: AppTextStyles.price,
                            ),
                          ],
                        ),
                      ),
                      if (o.items.last != i)
                        const Divider(height: 1),
                    ],
                    const Divider(),
                    _SubRow(
                      label: 'Subtotal',
                      value: o.subtotal,
                    ),
                    const SizedBox(height: 4),
                    _SubRow(
                      label: switch (o.deliveryOption) {
                        DeliveryOption.standard => 'Standard Parcel Delivery',
                        DeliveryOption.express => 'Express Parcel Delivery',
                        DeliveryOption.home => 'Home Delivery',
                      },
                      value: o.deliveryFee,
                    ),
                    const SizedBox(height: 4),
                    _SubRow(
                      label:
                          'VAT (${(o.vatRate * 100).toStringAsFixed(1)}%)',
                      value: o.vatAmount,
                    ),
                    const Divider(),
                    Row(
                      children: [
                        Text('Total', style: AppTextStyles.titleMd),
                        const Spacer(),
                        Text(
                          '€ ${o.total.toStringAsFixed(2)}',
                          style: AppTextStyles.priceLg,
                        ),
                      ],
                    ),
                    // Per-option notice:
                    //  - Parcel orders (Standard/Express) → damage
                    //    compensation + the quick phone call mention.
                    //  - Home Delivery → free-radius mention.
                    const SizedBox(height: 6),
                    Consumer(
                      builder: (_, ref, _) {
                        final cfg =
                            ref.watch(deliveryConfigStreamProvider).value ??
                                const DeliveryConfig();

                        final isParcel = o.deliveryOption.isParcel;
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (isParcel)
                              _Note(
                                icon: Icons.shield_outlined,
                                text:
                                    'If your parcel arrives damaged, you will '
                                    'receive a € ${cfg.damageCompensation.toStringAsFixed(2)} compensation.',
                              ),
                            if (isParcel) const SizedBox(height: 6),
                            // Phone-call note — shown for ALL three options.
                            _Note(
                              icon: Icons.phone_in_talk_outlined,
                              text:
                                  'We will give you a quick phone call to '
                                  'confirm details before accepting the order.',
                            ),
                            // Free-radius caption — only for Home Delivery.
                            if (!isParcel) ...[
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  const Icon(
                                    Icons.local_shipping_outlined,
                                    size: 14,
                                    color: AppColors.success,
                                  ),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      'Free within ${cfg.homeFreeRadiusKm.toStringAsFixed(0)} km of the store',
                                      style: AppTextStyles.caption.copyWith(
                                        color: AppColors.success,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Payment: ${o.paymentMethod.name == 'card' ? 'Card' : 'Cash on delivery'}',
                      style: AppTextStyles.caption,
                    ),
                  ],
                ),
              ),

              const SizedBox(height: Sp.lg),
              _CancellationSection(order: o),

              const SizedBox(height: Sp.xl),
              OutlinedButton(
                onPressed: () => context.go('/'),
                child: const Text('Back to home'),
              ),
            ],
          );
        },
      ),
    );
  }

  Color _statusColor(OrderStatus s) => switch (s) {
        OrderStatus.pending => AppColors.warning,
        OrderStatus.confirmed => AppColors.info,
        OrderStatus.ready => AppColors.navy,
        OrderStatus.delivered => AppColors.success,
        OrderStatus.cancelled => AppColors.error,
        OrderStatus.cancellationRequested => AppColors.warning,
      };

  Color _paymentColor(PaymentStatus s) => switch (s) {
        PaymentStatus.pending => AppColors.warning,
        PaymentStatus.paid => AppColors.success,
        PaymentStatus.refunded => AppColors.info,
        PaymentStatus.failed => AppColors.error,
      };
}

class _ConfirmationCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(Sp.md),
      decoration: BoxDecoration(
        color: AppColors.lime,
        borderRadius: BorderRadius.circular(Rd.md),
      ),
      child: const Row(
        children: [
          Icon(Icons.check_circle_rounded, color: AppColors.navy, size: 36),
          SizedBox(width: Sp.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Order placed!',
                  style: TextStyle(
                    color: AppColors.navy,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'We\'ll contact you to finalize payment and delivery.',
                  style: TextStyle(color: AppColors.navy, fontSize: 13),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Shown near the bottom of the customer's order detail page.
///  * `pending` / `confirmed`     → big "Request cancellation" button
///  * `cancellationRequested`     → "Awaiting admin response" notice
///  * any state, with `cancellationDeclineReason` set → red "Declined" note
///  * `delivered` / `cancelled`   → nothing (terminal states)
class _CancellationSection extends ConsumerStatefulWidget {
  const _CancellationSection({required this.order});
  final AppOrder order;

  @override
  ConsumerState<_CancellationSection> createState() =>
      _CancellationSectionState();
}

class _CancellationSectionState
    extends ConsumerState<_CancellationSection> {
  bool _busy = false;

  Future<void> _request() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Rd.lg)),
        title: const Text('Request cancellation?'),
        content: Text(
          widget.order.paymentMethod == PaymentMethod.card
              ? 'The shop owner will review your request. If approved, '
                  'your card will be refunded.'
              : 'The shop owner will review your request and confirm.',
          style: AppTextStyles.bodySecondary,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep order'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.error),
            child: const Text('Request cancellation'),
          ),
        ],
      ),
    );
    if (ok != true) return;

    setState(() => _busy = true);
    try {
      await ref
          .read(orderServiceProvider)
          .requestCancellation(widget.order.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Cancellation requested.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final o = widget.order;
    final canRequest = o.status == OrderStatus.pending ||
        o.status == OrderStatus.confirmed;
    final isRequested = o.status == OrderStatus.cancellationRequested;
    final declineReason = o.cancellationDeclineReason;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Decline notice (sticky — shows even after admin restores status)
        if (declineReason != null && declineReason.isNotEmpty) ...[
          Container(
            padding: const EdgeInsets.all(Sp.md),
            decoration: BoxDecoration(
              color: AppColors.error.withAlpha(30),
              borderRadius: BorderRadius.circular(Rd.md),
              border: Border.all(color: AppColors.error.withAlpha(80)),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.info_outline_rounded,
                    color: AppColors.error, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Cancellation declined',
                        style: AppTextStyles.titleSm
                            .copyWith(color: AppColors.error),
                      ),
                      const SizedBox(height: 2),
                      Text(declineReason, style: AppTextStyles.caption),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: Sp.md),
        ],

        if (isRequested)
          Container(
            padding: const EdgeInsets.all(Sp.md),
            decoration: BoxDecoration(
              color: AppColors.warning.withAlpha(30),
              borderRadius: BorderRadius.circular(Rd.md),
              border: Border.all(color: AppColors.warning.withAlpha(80)),
            ),
            child: Row(
              children: [
                const Icon(Icons.schedule_rounded,
                    color: AppColors.warning, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Cancellation requested — awaiting admin response.',
                    style: AppTextStyles.caption,
                  ),
                ),
              ],
            ),
          )
        else if (canRequest)
          OutlinedButton.icon(
            onPressed: _busy ? null : _request,
            icon: _busy
                ? const SizedBox(
                    height: 18,
                    width: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(
                    Icons.cancel_outlined,
                    size: 18,
                    color: AppColors.error,
                  ),
            label: const Text(
              'Request cancellation',
              style: TextStyle(color: AppColors.error),
            ),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              side: const BorderSide(color: AppColors.error),
            ),
          ),
      ],
    );
  }
}

/// Compact gold-pale info row used for delivery-related disclosures
/// (damage compensation, phone-call mention, free-radius mention).
class _Note extends StatelessWidget {
  const _Note({required this.icon, required this.text});
  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.goldPale,
        borderRadius: BorderRadius.circular(Rd.sm),
      ),
      child: Row(
        children: [
          Icon(icon, size: 16, color: AppColors.goldDark),
          const SizedBox(width: 6),
          Expanded(
            child: Text(
              text,
              style: AppTextStyles.caption.copyWith(
                color: AppColors.goldDark,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SubRow extends StatelessWidget {
  const _SubRow({required this.label, required this.value});
  final String label;
  final double value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(label, style: AppTextStyles.bodySecondary),
        ),
        Text(
          '€ ${value.toStringAsFixed(2)}',
          style: AppTextStyles.body,
        ),
      ],
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(Sp.md),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(Rd.md),
        boxShadow: AppShadows.card,
      ),
      child: child,
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.label, required this.color});
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withAlpha(25),
        borderRadius: BorderRadius.circular(Rd.full),
        border: Border.all(color: color.withAlpha(100)),
      ),
      child: Text(
        label,
        style: AppTextStyles.badge.copyWith(
          color: color,
          fontSize: 11,
        ),
      ),
    );
  }
}
