import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/models/address.dart';
import '../../../shared/services/address_service.dart';

class AddressesScreen extends ConsumerWidget {
  const AddressesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final addresses = ref.watch(addressesStreamProvider);
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('My addresses')),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: AppColors.navy,
        foregroundColor: Colors.white,
        onPressed: () => context.push('/addresses/new'),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add address'),
      ),
      body: addresses.when(
        loading: () => const Center(
            child: CircularProgressIndicator(strokeWidth: 2)),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (list) {
          if (list.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(Sp.xl),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.location_off_outlined,
                        size: 72, color: AppColors.divider),
                    const SizedBox(height: Sp.lg),
                    Text('No saved addresses', style: AppTextStyles.titleLg),
                    const SizedBox(height: Sp.sm),
                    Text(
                      'Tap the button below to add a delivery address',
                      style: AppTextStyles.bodySecondary,
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            );
          }
          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(
                Sp.md, Sp.md, Sp.md, 80),
            itemCount: list.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (_, i) => _AddressTile(address: list[i]),
          );
        },
      ),
    );
  }
}

class _AddressTile extends ConsumerWidget {
  const _AddressTile({required this.address});
  final DeliveryAddress address;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Container(
      padding: const EdgeInsets.all(Sp.md),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(Rd.md),
        boxShadow: AppShadows.card,
        border: address.isDefault
            ? Border.all(color: AppColors.lime, width: 2)
            : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.location_on_outlined,
                  size: 18, color: AppColors.navy),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  address.label.isEmpty ? address.fullName : address.label,
                  style: AppTextStyles.titleSm,
                ),
              ),
              if (address.isDefault)
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: AppColors.lime,
                    borderRadius: BorderRadius.circular(Rd.full),
                  ),
                  child: Text(
                    'Default',
                    style: AppTextStyles.badge.copyWith(
                      color: AppColors.navy,
                      fontSize: 10,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: Sp.sm),
          Text(address.fullName, style: AppTextStyles.bodySecondary),
          Text(address.oneLine, style: AppTextStyles.bodySecondary),
          Text(address.phone, style: AppTextStyles.bodySecondary),
          const SizedBox(height: Sp.sm),
          const Divider(height: 1),
          const SizedBox(height: Sp.xs),
          Row(
            children: [
              TextButton.icon(
                icon: const Icon(Icons.edit_outlined, size: 16),
                label: const Text('Edit'),
                onPressed: () =>
                    context.push('/addresses/edit', extra: address),
                style: TextButton.styleFrom(
                    foregroundColor: AppColors.navy,
                    textStyle: AppTextStyles.caption
                        .copyWith(fontWeight: FontWeight.w600)),
              ),
              const SizedBox(width: Sp.sm),
              TextButton.icon(
                icon: const Icon(Icons.delete_outline_rounded,
                    size: 16, color: AppColors.error),
                label: const Text('Delete',
                    style: TextStyle(color: AppColors.error)),
                onPressed: () =>
                    ref.read(addressServiceProvider).delete(address.id),
                style: TextButton.styleFrom(
                    textStyle: AppTextStyles.caption
                        .copyWith(fontWeight: FontWeight.w600)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
