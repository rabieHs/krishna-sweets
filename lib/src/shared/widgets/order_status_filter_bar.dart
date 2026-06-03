import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../models/order.dart';

/// Horizontal "All / Pending / Confirmed / Ready / Delivered / Cancelled" chips.
///
/// `selected == null` means "All".
class OrderStatusFilterBar extends StatelessWidget {
  const OrderStatusFilterBar({
    super.key,
    required this.selected,
    required this.onChanged,
  });

  final OrderStatus? selected;
  final ValueChanged<OrderStatus?> onChanged;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 48,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          _Chip(
            label: 'All',
            active: selected == null,
            onTap: () => onChanged(null),
          ),
          for (final s in OrderStatus.values)
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: _Chip(
                label: _label(s),
                active: selected == s,
                onTap: () => onChanged(s),
              ),
            ),
        ],
      ),
    );
  }

  static String _label(OrderStatus s) => switch (s) {
        OrderStatus.pending => 'Waiting',
        OrderStatus.confirmed => 'Confirmed',
        OrderStatus.ready => 'Ready',
        OrderStatus.delivered => 'Completed',
        OrderStatus.cancelled => 'Cancelled',
        OrderStatus.cancellationRequested => 'Cancel requests',
      };
}

class _Chip extends StatelessWidget {
  const _Chip({
    required this.label,
    required this.active,
    required this.onTap,
  });
  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: active ? AppColors.navy : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: active ? AppColors.navy : AppColors.divider,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: active ? Colors.white : AppColors.textSecondary,
            fontWeight: FontWeight.w600,
            fontSize: 13,
          ),
        ),
      ),
    );
  }
}
