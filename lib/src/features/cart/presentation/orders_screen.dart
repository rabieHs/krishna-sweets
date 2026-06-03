import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/models/order.dart';
import '../../../shared/services/order_service.dart';
import '../../../shared/widgets/order_status_filter_bar.dart';

class OrdersScreen extends ConsumerStatefulWidget {
  const OrdersScreen({super.key});

  @override
  ConsumerState<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends ConsumerState<OrdersScreen> {
  OrderStatus? _filter;

  @override
  Widget build(BuildContext context) {
    final orders = ref.watch(myOrdersStreamProvider);
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('My orders')),
      body: Column(
        children: [
          const SizedBox(height: Sp.sm),
          OrderStatusFilterBar(
            selected: _filter,
            onChanged: (s) => setState(() => _filter = s),
          ),
          const Divider(height: 1),
          Expanded(
            child: orders.when(
              loading: () => const Center(
                  child: CircularProgressIndicator(strokeWidth: 2)),
              error: (e, _) => Center(child: Text('$e')),
              data: (all) {
                final list = _filter == null
                    ? all
                    : all.where((o) => o.status == _filter).toList();

                if (list.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(Sp.xl),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.shopping_bag_outlined,
                              size: 72, color: AppColors.divider),
                          const SizedBox(height: Sp.lg),
                          Text(
                            _filter == null
                                ? 'No orders yet'
                                : 'No orders with this status',
                            style: AppTextStyles.titleLg,
                            textAlign: TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  );
                }

                return ListView.separated(
                  padding: const EdgeInsets.all(Sp.md),
                  itemCount: list.length,
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: 10),
                  itemBuilder: (_, i) => _OrderTile(order: list[i]),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _OrderTile extends StatelessWidget {
  const _OrderTile({required this.order});
  final AppOrder order;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => context.push('/order/${order.id}'),
      child: Container(
        padding: const EdgeInsets.all(Sp.md),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(Rd.md),
          boxShadow: AppShadows.card,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'Order #${order.id.substring(0, 6).toUpperCase()}',
                  style: AppTextStyles.titleSm,
                ),
                const Spacer(),
                const Icon(Icons.chevron_right_rounded,
                    size: 20, color: AppColors.textSecondary),
              ],
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Text(
                  '${order.items.length} item${order.items.length > 1 ? 's' : ''} · '
                  '€ ${order.total.toStringAsFixed(2)}',
                  style: AppTextStyles.body,
                ),
                const Spacer(),
                Text(
                  DateFormat('dd MMM yyyy').format(order.createdAt),
                  style: AppTextStyles.caption,
                ),
              ],
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                _StatusPill(status: order.status),
                const SizedBox(width: Sp.sm),
                _PaymentPill(paymentStatus: order.paymentStatus),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.status});
  final OrderStatus status;

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (status) {
      OrderStatus.pending => ('Pending', AppColors.warning),
      OrderStatus.confirmed => ('Confirmed', AppColors.info),
      OrderStatus.ready => ('Ready', AppColors.navy),
      OrderStatus.delivered => ('Delivered', AppColors.success),
      OrderStatus.cancelled => ('Cancelled', AppColors.error),
      OrderStatus.cancellationRequested => (
          'Cancel requested',
          AppColors.warning,
        ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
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

class _PaymentPill extends StatelessWidget {
  const _PaymentPill({required this.paymentStatus});
  final PaymentStatus paymentStatus;

  @override
  Widget build(BuildContext context) {
    final isPaid = paymentStatus == PaymentStatus.paid;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: isPaid
            ? AppColors.lime
            : AppColors.divider,
        borderRadius: BorderRadius.circular(Rd.full),
      ),
      child: Text(
        paymentStatus.name,
        style: AppTextStyles.badge.copyWith(
          color: isPaid ? AppColors.navy : AppColors.textSecondary,
          fontSize: 11,
        ),
      ),
    );
  }
}
