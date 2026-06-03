import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/logging/app_logger.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/models/delivery.dart';
import '../../../shared/services/payment_config_service.dart';
import 'admin_guard.dart';

class AdminPaymentsScreen extends ConsumerWidget {
  const AdminPaymentsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(paymentConfigStreamProvider);

    return AdminGuard(
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(title: const Text('Payments')),
        body: async.when(
          loading: () => const Center(
              child: CircularProgressIndicator(strokeWidth: 2)),
          error: (e, _) => Center(child: Text('$e')),
          data: (cfg) {
            return ListView(
              padding: const EdgeInsets.all(Sp.md),
              children: [
                Container(
                  padding: const EdgeInsets.all(Sp.md),
                  decoration: BoxDecoration(
                    color: AppColors.goldPale,
                    borderRadius: BorderRadius.circular(Rd.md),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.info_outline_rounded,
                          size: 18, color: AppColors.goldDark),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'When card payment is OFF, customers see only '
                          '"Cash on delivery" at checkout. Turn it ON once '
                          'Stripe approves your business account.',
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.goldDark,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: Sp.lg),

                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(Rd.md),
                    boxShadow: AppShadows.card,
                  ),
                  child: SwitchListTile(
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: Sp.md,
                      vertical: 8,
                    ),
                    activeThumbColor: AppColors.gold,
                    title: const Text(
                      'Card payment (Stripe)',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                    subtitle: Text(
                      cfg.stripeEnabled
                          ? 'Customers can pay by card on the next checkout step.'
                          : 'Customers will pay cash on delivery.',
                      style: AppTextStyles.caption,
                    ),
                    value: cfg.stripeEnabled,
                    onChanged: (v) async {
                      try {
                        await ref
                            .read(paymentConfigServiceProvider)
                            .setStripeEnabled(v);
                      } catch (e, s) {
                        AppLogger.error('admin.setStripeEnabled',
                            error: e, stack: s);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('$e')),
                          );
                        }
                      }
                    },
                  ),
                ),

                const SizedBox(height: Sp.lg),
                Text('Stripe keys', style: AppTextStyles.titleMd),
                const SizedBox(height: 4),
                Text(
                  'Paste these from your Stripe dashboard. The publishable '
                  'key ships to the app; the secret key stays on the server '
                  'and is only used by the payment Cloud Function.',
                  style: AppTextStyles.caption,
                ),
                const SizedBox(height: Sp.sm),
                _StripeKeysFields(current: cfg),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _StripeKeysFields extends ConsumerStatefulWidget {
  const _StripeKeysFields({required this.current});
  final PaymentConfig current;

  @override
  ConsumerState<_StripeKeysFields> createState() => _StripeKeysFieldsState();
}

class _StripeKeysFieldsState extends ConsumerState<_StripeKeysFields> {
  late final _publishable =
      TextEditingController(text: widget.current.stripePublishableKey ?? '');
  late final _secret =
      TextEditingController(text: widget.current.stripeSecretKey ?? '');
  bool _busy = false;
  bool _showSecret = false;

  @override
  void dispose() {
    _publishable.dispose();
    _secret.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    try {
      final pub = _publishable.text.trim();
      final sec = _secret.text.trim();
      await ref.read(paymentConfigServiceProvider).save(
            PaymentConfig(
              stripeEnabled: widget.current.stripeEnabled,
              stripePublishableKey: pub.isEmpty ? null : pub,
              stripeSecretKey: sec.isEmpty ? null : sec,
            ),
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Stripe keys saved')),
        );
      }
    } catch (e, s) {
      AppLogger.error('admin.saveStripeKeys', error: e, stack: s);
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Publishable key', style: AppTextStyles.caption),
        const SizedBox(height: 4),
        TextField(
          controller: _publishable,
          decoration: const InputDecoration(
            hintText: 'pk_live_xxx or pk_test_xxx',
            prefixIcon: Icon(Icons.vpn_key_rounded, size: 20),
          ),
        ),
        const SizedBox(height: Sp.md),

        Text('Secret key', style: AppTextStyles.caption),
        const SizedBox(height: 4),
        TextField(
          controller: _secret,
          obscureText: !_showSecret,
          decoration: InputDecoration(
            hintText: 'sk_live_xxx or sk_test_xxx',
            prefixIcon: const Icon(Icons.lock_rounded, size: 20),
            suffixIcon: IconButton(
              icon: Icon(
                _showSecret
                    ? Icons.visibility_off_outlined
                    : Icons.visibility_outlined,
                size: 20,
              ),
              onPressed: () => setState(() => _showSecret = !_showSecret),
            ),
          ),
        ),
        const SizedBox(height: Sp.sm),

        SizedBox(
          height: 48,
          child: OutlinedButton.icon(
            onPressed: _busy ? null : _save,
            icon: _busy
                ? const SizedBox(
                    height: 18,
                    width: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.save_rounded, size: 18),
            label: const Text('Save keys'),
          ),
        ),
      ],
    );
  }
}
