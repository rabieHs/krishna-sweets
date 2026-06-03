import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/logging/app_logger.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/models/delivery.dart';
import '../../../shared/services/delivery_config_service.dart';
import 'admin_guard.dart';

class AdminDeliveryScreen extends ConsumerStatefulWidget {
  const AdminDeliveryScreen({super.key});

  @override
  ConsumerState<AdminDeliveryScreen> createState() =>
      _AdminDeliveryScreenState();
}

class _AdminDeliveryScreenState
    extends ConsumerState<AdminDeliveryScreen> {
  final _formKey = GlobalKey<FormState>();

  // Parcel options (fixed price)
  final _standardPrice = TextEditingController();
  final _expressPrice = TextEditingController();
  final _damageCompensation = TextEditingController();

  // Home Delivery (distance-based)
  final _homeFreeRadius = TextEditingController();
  final _homeBracket = TextEditingController();
  final _homePerBracket = TextEditingController();

  // Tax
  final _vat = TextEditingController();

  bool _busy = false;
  bool _seeded = false;

  @override
  void dispose() {
    _standardPrice.dispose();
    _expressPrice.dispose();
    _damageCompensation.dispose();
    _homeFreeRadius.dispose();
    _homeBracket.dispose();
    _homePerBracket.dispose();
    _vat.dispose();
    super.dispose();
  }

  void _seed(DeliveryConfig cfg) {
    if (_seeded) return;
    _seeded = true;
    _standardPrice.text = cfg.standardPrice.toStringAsFixed(2);
    _expressPrice.text = cfg.expressPrice.toStringAsFixed(2);
    _damageCompensation.text = cfg.damageCompensation.toStringAsFixed(2);
    _homeFreeRadius.text = cfg.homeFreeRadiusKm.toStringAsFixed(0);
    _homeBracket.text = cfg.homeBracketKm.toStringAsFixed(0);
    _homePerBracket.text = cfg.homePerBracketPrice.toStringAsFixed(2);
    _vat.text = (cfg.vatRate * 100).toStringAsFixed(1);
  }

  double _parseDouble(String text, double fallback) {
    return double.tryParse(text.replaceAll(',', '.')) ?? fallback;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);
    try {
      final cfg = DeliveryConfig(
        standardPrice: _parseDouble(_standardPrice.text, 5),
        expressPrice: _parseDouble(_expressPrice.text, 8),
        damageCompensation: _parseDouble(_damageCompensation.text, 5),
        homeFreeRadiusKm: _parseDouble(_homeFreeRadius.text, 25),
        homeBracketKm: _parseDouble(_homeBracket.text, 10),
        homePerBracketPrice: _parseDouble(_homePerBracket.text, 5),
        vatRate: _parseDouble(_vat.text, 5.5) / 100,
      );
      await ref.read(deliveryConfigServiceProvider).save(cfg);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Delivery settings saved')),
        );
      }
    } catch (e, s) {
      AppLogger.error('admin.saveDeliveryConfig', error: e, stack: s);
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
    final async = ref.watch(deliveryConfigStreamProvider);

    return AdminGuard(
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(title: const Text('Delivery & VAT')),
        body: async.when(
          loading: () => const Center(
              child: CircularProgressIndicator(strokeWidth: 2)),
          error: (e, _) => Center(child: Text('$e')),
          data: (cfg) {
            _seed(cfg);
            return Form(
              key: _formKey,
              child: ListView(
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
                            'Standard / Express are fixed-price parcel '
                            'shipments. Home Delivery is distance-based: '
                            'free within the radius, then a surcharge per '
                            'bracket of distance.',
                            style: AppTextStyles.caption.copyWith(
                              color: AppColors.goldDark,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // ─── Standard Parcel Delivery ──────────────────────
                  const SizedBox(height: Sp.lg),
                  Text('Standard Parcel Delivery (5–7 days)',
                      style: AppTextStyles.titleMd),
                  const SizedBox(height: Sp.sm),
                  TextFormField(
                    controller: _standardPrice,
                    keyboardType: const TextInputType.numberWithOptions(
                        decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Price',
                      hintText: '5.00',
                      prefixIcon:
                          Icon(Icons.local_shipping_outlined, size: 20),
                      suffixText: '€',
                    ),
                    validator: _priceValidator,
                  ),

                  // ─── Express Parcel Delivery ───────────────────────
                  const SizedBox(height: Sp.lg),
                  Text('Express Parcel Delivery (2–3 days)',
                      style: AppTextStyles.titleMd),
                  const SizedBox(height: Sp.sm),
                  TextFormField(
                    controller: _expressPrice,
                    keyboardType: const TextInputType.numberWithOptions(
                        decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Price',
                      hintText: '8.00',
                      prefixIcon: Icon(Icons.flash_on_rounded, size: 20),
                      suffixText: '€',
                    ),
                    validator: _priceValidator,
                  ),

                  // ─── Damage compensation ────────────────────────────
                  const SizedBox(height: Sp.lg),
                  Text('Parcel damage compensation',
                      style: AppTextStyles.titleMd),
                  const SizedBox(height: 4),
                  Text(
                    'Shown as a notice on the Standard and Express options. '
                    'If a parcel arrives damaged, the customer is told they '
                    'will receive this amount as compensation.',
                    style: AppTextStyles.caption,
                  ),
                  const SizedBox(height: Sp.sm),
                  TextFormField(
                    controller: _damageCompensation,
                    keyboardType: const TextInputType.numberWithOptions(
                        decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Compensation amount',
                      hintText: '5.00',
                      prefixIcon: Icon(Icons.shield_outlined, size: 20),
                      suffixText: '€',
                    ),
                    validator: _priceValidator,
                  ),

                  // ─── Home Delivery (distance-based) ─────────────────
                  const SizedBox(height: Sp.lg),
                  Text('Home Delivery (2–4 days)',
                      style: AppTextStyles.titleMd),
                  const SizedBox(height: 4),
                  Text(
                    'Driver delivers to the door. Free within the radius, '
                    'then a surcharge per bracket of distance.',
                    style: AppTextStyles.caption,
                  ),
                  const SizedBox(height: Sp.sm),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _homeFreeRadius,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration: const InputDecoration(
                            labelText: 'Free within',
                            hintText: '25',
                            prefixIcon:
                                Icon(Icons.adjust_rounded, size: 20),
                            suffixText: 'km',
                          ),
                          validator: _kmValidator,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextFormField(
                          controller: _homeBracket,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration: const InputDecoration(
                            labelText: 'Bracket',
                            hintText: '10',
                            prefixIcon:
                                Icon(Icons.straighten_rounded, size: 20),
                            suffixText: 'km',
                          ),
                          validator: _kmValidator,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: Sp.sm),
                  TextFormField(
                    controller: _homePerBracket,
                    keyboardType: const TextInputType.numberWithOptions(
                        decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Surcharge per bracket',
                      hintText: '5.00',
                      prefixIcon: Icon(Icons.euro_rounded, size: 20),
                      suffixText: '€',
                    ),
                    validator: _priceValidator,
                  ),

                  // ─── VAT ────────────────────────────────────────────
                  const SizedBox(height: Sp.lg),
                  Text('VAT rate', style: AppTextStyles.titleMd),
                  const SizedBox(height: 4),
                  Text(
                    'French VAT for prepared food is 5.5%.',
                    style: AppTextStyles.caption,
                  ),
                  const SizedBox(height: Sp.sm),
                  TextFormField(
                    controller: _vat,
                    keyboardType: const TextInputType.numberWithOptions(
                        decimal: true),
                    decoration: const InputDecoration(
                      hintText: '5.5',
                      prefixIcon: Icon(Icons.percent_rounded, size: 20),
                      suffixText: '%',
                    ),
                    validator: (v) {
                      final n =
                          double.tryParse((v ?? '').replaceAll(',', '.'));
                      if (n == null || n < 0 || n > 30) {
                        return 'Enter a percentage between 0 and 30';
                      }
                      return null;
                    },
                  ),

                  const SizedBox(height: Sp.xl),
                  SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: ElevatedButton.icon(
                      onPressed: _busy ? null : _save,
                      icon: _busy
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white),
                            )
                          : const Icon(Icons.save_rounded, size: 18),
                      label: const Text('Save changes'),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  String? _priceValidator(String? v) {
    final n = double.tryParse((v ?? '').replaceAll(',', '.'));
    if (n == null || n < 0) return 'Enter a valid price';
    return null;
  }

  String? _kmValidator(String? v) {
    final n = double.tryParse((v ?? '').replaceAll(',', '.'));
    if (n == null || n <= 0) return 'Enter a positive number';
    return null;
  }
}
