import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/logging/app_logger.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/models/delivery.dart';
import '../../../shared/models/order.dart';
import '../../../shared/services/admin_catalog_service.dart';
import '../../../shared/services/order_service.dart';
import '../../../shared/services/refund_service.dart';
import '../../../shared/widgets/order_status_filter_bar.dart';
import 'admin_guard.dart';

class AdminOrdersScreen extends ConsumerStatefulWidget {
  const AdminOrdersScreen({super.key});

  @override
  ConsumerState<AdminOrdersScreen> createState() =>
      _AdminOrdersScreenState();
}

class _AdminOrdersScreenState extends ConsumerState<AdminOrdersScreen> {
  OrderStatus? _filter;

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(adminOrdersStreamProvider);
    return AdminGuard(
      child: Scaffold(
        appBar: AppBar(title: const Text('Orders')),
        body: Column(
          children: [
            const SizedBox(height: 8),
            OrderStatusFilterBar(
              selected: _filter,
              onChanged: (s) => setState(() => _filter = s),
            ),
            const Divider(height: 1),
            Expanded(
              child: async.when(
                loading: () => const Center(
                  child: CircularProgressIndicator(),
                ),
                error: (e, _) => Center(child: Text('$e')),
                data: (all) {
                  final list = _filter == null
                      ? all
                      : all.where((o) => o.status == _filter).toList();
                  if (list.isEmpty) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          _filter == null
                              ? 'No orders yet.'
                              : 'No orders with this status.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    );
                  }
                  return ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: list.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (_, i) => _OrderTile(order: list[i]),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OrderTile extends ConsumerWidget {
  const _OrderTile({required this.order});
  final AppOrder order;

  /// Convert any French local mobile (`06 12 34 56 78`, `+33 6 12...`) to a
  /// pure `+33XXXXXXXXX` form that wa.me / tel: URIs accept.
  String _e164(String raw) {
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.startsWith('33') && digits.length == 11) return '+$digits';
    if (digits.startsWith('0') && digits.length == 10) {
      return '+33${digits.substring(1)}';
    }
    return '+$digits';
  }

  Future<void> _openWhatsApp(BuildContext context, AppOrder o) async {
    final raw = o.whatsappPhone.isNotEmpty
        ? o.whatsappPhone
        : o.address.phone;
    if (raw.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No phone number on this order.')),
      );
      return;
    }
    final number = _e164(raw).replaceAll('+', '');
    final msg = Uri.encodeComponent(
      "Hello ${o.address.fullName}, this is Krishna Sweets & Snacks "
      "regarding your order #${o.id.substring(0, 6).toUpperCase()} "
      "(€ ${o.total.toStringAsFixed(2)}).",
    );
    final uri = Uri.parse('https://wa.me/$number?text=$msg');
    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not open WhatsApp.')),
        );
      }
    } catch (e, s) {
      AppLogger.error('admin.openWhatsApp', error: e, stack: s);
    }
  }

  Future<void> _openCall(BuildContext context, AppOrder o) async {
    final raw = o.address.phone.isNotEmpty
        ? o.address.phone
        : o.whatsappPhone;
    if (raw.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No phone number on this order.')),
      );
      return;
    }
    final uri = Uri.parse('tel:${_e164(raw)}');
    try {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (e, s) {
      AppLogger.error('admin.openCall', error: e, stack: s);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Card(
      child: ExpansionTile(
        tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        title: Text(
          '#${order.id.substring(0, 6).toUpperCase()} · '
          '€ ${order.total.toStringAsFixed(2)}',
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          '${order.items.length} items · '
          '${DateFormat('dd MMM, HH:mm').format(order.createdAt)}\n'
          'status: ${order.status.name} · '
          'payment: ${order.paymentStatus.name}',
        ),
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              '${order.address.fullName} · ${order.address.phone}\n'
              '${order.address.oneLine}',
              style: const TextStyle(color: AppColors.textSecondary),
            ),
          ),
          const SizedBox(height: 8),

          // WhatsApp + call buttons — owner can reach the customer in 1 tap.
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(
                    Icons.chat_rounded,
                    size: 18,
                    color: Color(0xFF25D366),
                  ),
                  label: const Text(
                    'WhatsApp',
                    style: TextStyle(color: Color(0xFF25D366)),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: Color(0xFF25D366)),
                    minimumSize: const Size.fromHeight(40),
                  ),
                  onPressed: () => _openWhatsApp(context, order),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  icon: const Icon(Icons.phone_outlined, size: 18),
                  label: const Text('Call'),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size.fromHeight(40),
                  ),
                  onPressed: () => _openCall(context, order),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Delivery + payment summary
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: AppColors.cream,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Delivery: ${order.deliveryOption.name} '
                  '· € ${order.deliveryFee.toStringAsFixed(2)}',
                  style: const TextStyle(fontSize: 12),
                ),
                Text(
                  'VAT: € ${order.vatAmount.toStringAsFixed(2)} '
                  '(${(order.vatRate * 100).toStringAsFixed(1)}%)',
                  style: const TextStyle(fontSize: 12),
                ),
                Text(
                  'Payment: ${order.paymentMethod.name} '
                  '· ${order.paymentStatus.name}',
                  style: const TextStyle(fontSize: 12),
                ),
                if (order.whatsappPhone.isNotEmpty)
                  Text(
                    'WhatsApp: ${order.whatsappPhone}',
                    style: const TextStyle(fontSize: 12),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          for (final i in order.items)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Expanded(child: Text('${i.quantity}× ${i.displayName('en')}')),
                  Text('€ ${i.lineTotal.toStringAsFixed(2)}'),
                ],
              ),
            ),

          // Cancellation request panel — only when the customer has asked.
          if (order.status == OrderStatus.cancellationRequested) ...[
            const Divider(),
            _CancellationRequestPanel(order: order),
          ],

          const Divider(),
          Row(
            children: [
              const Text('Update status: '),
              const SizedBox(width: 8),
              Expanded(
                child: DropdownButton<OrderStatus>(
                  isExpanded: true,
                  value: order.status,
                  items: [
                    for (final s in OrderStatus.values)
                      DropdownMenuItem(value: s, child: Text(s.name)),
                  ],
                  onChanged: (s) {
                    if (s == null) return;
                    ref
                        .read(adminCatalogServiceProvider)
                        .updateOrderStatus(order.id, s);
                  },
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Approve / Decline buttons that the admin sees when a customer has
/// requested cancellation. Approve calls the `refundOrder` Cloud Function
/// (issues Stripe refund for card orders, just cancels for cash orders).
/// Decline asks for a reason and restores the prior status.
class _CancellationRequestPanel extends ConsumerStatefulWidget {
  const _CancellationRequestPanel({required this.order});
  final AppOrder order;

  @override
  ConsumerState<_CancellationRequestPanel> createState() =>
      _CancellationRequestPanelState();
}

class _CancellationRequestPanelState
    extends ConsumerState<_CancellationRequestPanel> {
  bool _busy = false;

  Future<void> _approve() async {
    final isCard = widget.order.paymentMethod == PaymentMethod.card &&
        widget.order.paymentStatus == PaymentStatus.paid;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Approve cancellation?'),
        content: Text(
          isCard
              ? 'A Stripe refund of € ${widget.order.total.toStringAsFixed(2)} will be issued to the customer\'s card.'
              : 'Order will be cancelled. No refund needed (cash on delivery).',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Approve'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(refundServiceProvider)
          .approveCancellationAndRefund(widget.order.id);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isCard ? 'Refund issued.' : 'Order cancelled.',
            ),
          ),
        );
      }
    } catch (e, s) {
      AppLogger.error('admin.refundOrder', error: e, stack: s);
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _decline() async {
    final ctrl = TextEditingController();
    final reason = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Decline cancellation'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'The customer will see this reason on their order page.',
              style: TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              maxLines: 3,
              decoration: const InputDecoration(
                hintText: 'e.g. Order has already been prepared.',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () =>
                Navigator.pop(ctx, ctrl.text.trim()),
            child: const Text('Decline'),
          ),
        ],
      ),
    );
    if (reason == null || reason.isEmpty) return;
    setState(() => _busy = true);
    try {
      await ref
          .read(orderServiceProvider)
          .declineCancellation(widget.order.id, reason: reason);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Request declined.')),
        );
      }
    } catch (e, s) {
      AppLogger.error('admin.declineCancellation', error: e, stack: s);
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
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.warning.withAlpha(25),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.warning.withAlpha(80)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.cancel_schedule_send_rounded,
                  color: AppColors.warning, size: 18),
              const SizedBox(width: 6),
              const Text(
                'Cancellation requested',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _busy ? null : _approve,
                  icon: _busy
                      ? const SizedBox(
                          height: 16,
                          width: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : const Icon(Icons.check_rounded,
                          size: 16, color: AppColors.success),
                  label: const Text(
                    'Approve & refund',
                    style: TextStyle(color: AppColors.success),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: AppColors.success),
                    minimumSize: const Size.fromHeight(40),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _busy ? null : _decline,
                  icon: const Icon(Icons.close_rounded,
                      size: 16, color: AppColors.error),
                  label: const Text(
                    'Decline',
                    style: TextStyle(color: AppColors.error),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: AppColors.error),
                    minimumSize: const Size.fromHeight(40),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
