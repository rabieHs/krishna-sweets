import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/logging/app_logger.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/models/address.dart';
import '../../../shared/models/delivery.dart';
import '../../../shared/models/order.dart';
import '../../../shared/services/address_service.dart';
import '../../../shared/services/auth_service.dart';
import '../../../shared/services/cart_service.dart';
import '../../../shared/services/delivery_config_service.dart';
import '../../../shared/services/geocoding_service.dart';
import '../../../shared/services/order_service.dart';
import '../../../shared/services/payment_config_service.dart';
import '../../../shared/services/stripe_service.dart';

class CheckoutScreen extends ConsumerStatefulWidget {
  const CheckoutScreen({super.key});

  @override
  ConsumerState<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends ConsumerState<CheckoutScreen> {
  String? _selectedAddressId;
  DeliveryOption _delivery = DeliveryOption.standard;
  final _whatsappCtrl = TextEditingController();
  String? _whatsappSeedId;
  bool _placing = false;

  @override
  void dispose() {
    _whatsappCtrl.dispose();
    super.dispose();
  }

  /// Auto-fills the WhatsApp field with the chosen address's phone the
  /// first time we see that address, but lets the user keep their edit
  /// afterwards.
  void _seedWhatsapp(DeliveryAddress addr) {
    if (_whatsappSeedId == addr.id) return;
    _whatsappSeedId = addr.id;
    _whatsappCtrl.text = addr.phone;
  }

  /// Home Delivery requires the chosen address to be geocoded — otherwise
  /// we can't compute the distance-based fee. Standard + Express don't
  /// depend on coords and stay tappable always.
  void _onPickHome(bool homeAvailable) {
    if (!homeAvailable) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'We could not locate this address on the map. '
            'Pick an address suggestion to enable Home Delivery.',
          ),
        ),
      );
      return;
    }
    setState(() => _delivery = DeliveryOption.home);
  }

  /// Subtitle text shown under each delivery option — combines the speed
  /// ETA with the distance + free/surcharge hint.
  String _etaSubtitle({
    required String etaLabel,
    required bool addressLocated,
    required double? distanceKm,
    required DeliveryConfig cfg,
  }) {
    if (!addressLocated || distanceKm == null) {
      return '$etaLabel · Re-save the address to enable';
    }
    final km = distanceKm.toStringAsFixed(1);
    if (distanceKm <= cfg.homeFreeRadiusKm) {
      return '$etaLabel · $km km — within free zone';
    }
    return '$etaLabel · $km km — surcharge applies';
  }

  Future<void> _place({
    required DeliveryAddress addr,
    required DeliveryConfig deliveryCfg,
    required PaymentConfig paymentCfg,
    required PaymentMethod method,
    required double deliveryFee,
    double? distanceKm,
  }) async {
    final items = ref.read(cartProvider);
    if (items.isEmpty) return;

    final whatsapp = _whatsappCtrl.text.trim();
    if (whatsapp.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please enter a WhatsApp number')),
      );
      return;
    }

    setState(() => _placing = true);
    try {
      // Stripe path — charge first, place order on success.
      String? paymentIntentId;
      var paymentStatus = PaymentStatus.pending;

      if (method == PaymentMethod.card) {
        final pubKey = paymentCfg.stripePublishableKey ?? '';
        if (pubKey.isEmpty) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Card payment is not fully configured yet. Please try again later.',
                ),
              ),
            );
          }
          return;
        }
        final result = await ref.read(stripeServiceProvider).chargeCart(
              items: items,
              deliveryOption: _delivery,
              publishableKey: pubKey,
              distanceKm: distanceKm,
            );
        if (!result.success) {
          if (result.error != null && result.error != 'cancelled' && mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Payment failed: ${result.error}')),
            );
          }
          return;
        }
        paymentIntentId = result.paymentIntentId;
        paymentStatus = PaymentStatus.paid;
      }

      final id = await ref.read(orderServiceProvider).placeOrder(
            items: items,
            address: addr,
            deliveryOption: _delivery,
            deliveryFee: deliveryFee,
            vatRate: deliveryCfg.vatRate,
            paymentMethod: method,
            whatsappPhone: whatsapp,
            paymentIntentId: paymentIntentId,
            paymentStatus: paymentStatus,
          );
      await ref.read(cartProvider.notifier).clear();
      if (mounted) context.go('/order/$id?placed=1');
    } catch (e, s) {
      AppLogger.error(
        'order.placeOrder',
        error: e,
        stack: s,
        context: {'items': items.length},
      );
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => _placing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final items = ref.watch(cartProvider);
    final subtotal = items.fold<double>(0, (s, i) => s + i.lineTotal);
    final addresses = ref.watch(addressesStreamProvider);
    final user = ref.watch(appUserProvider).value;
    final deliveryCfg =
        ref.watch(deliveryConfigStreamProvider).value ?? const DeliveryConfig();
    final paymentCfg =
        ref.watch(paymentConfigStreamProvider).value ?? const PaymentConfig();

    if (user == null) {
      return _LoggedOutScaffold();
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Checkout')),
      body: addresses.when(
        loading: () => const Center(
            child: CircularProgressIndicator(strokeWidth: 2)),
        error: (e, _) => Center(child: Text('Error: $e')),
        data: (addrs) {
          final defaultId = addrs.firstWhere(
            (a) => a.isDefault,
            orElse: () => addrs.isNotEmpty
                ? addrs.first
                : DeliveryAddress(
                    id: '',
                    label: '',
                    fullName: '',
                    phone: '',
                    street: '',
                    city: '',
                    postalCode: ''),
          ).id;
          final chosenId = _selectedAddressId ?? defaultId;
          final chosen = addrs.where((a) => a.id == chosenId).firstOrNull;

          if (chosen != null && chosen.id.isNotEmpty) {
            _seedWhatsapp(chosen);
          }

          // Distance to chosen address — only Home Delivery uses it.
          double? distanceKm;
          if (chosen != null && chosen.hasCoords) {
            distanceKm = ref.read(geocodingServiceProvider).distanceKm(
                  storeCoords,
                  GeoCoords(chosen.lat!, chosen.lng!),
                );
          }
          final homeAvailable = distanceKm != null;

          final deliveryFee = deliveryCfg.feeFor(
            _delivery,
            distanceKm: distanceKm,
          );
          final taxable = subtotal + deliveryFee;
          final vat = taxable * deliveryCfg.vatRate;
          final grand = taxable + vat;

          // Stripe is OFF → cash on delivery is the only path.
          // Stripe is ON  → card payment becomes the only path (per spec).
          final method = paymentCfg.stripeEnabled
              ? PaymentMethod.card
              : PaymentMethod.cashOnDelivery;

          return Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(Sp.md),
                  children: [
                    // ─── Delivery address ────────────────────────────
                    _SectionHeader(
                      icon: Icons.location_on_outlined,
                      title: 'Delivery address',
                    ),
                    const SizedBox(height: Sp.sm),
                    if (addrs.isEmpty)
                      _EmptyAddressesCard()
                    else
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(Rd.md),
                          boxShadow: AppShadows.card,
                        ),
                        child: Column(
                          children: [
                            for (final a in addrs)
                              _AddressOption(
                                address: a,
                                selected: a.id == chosenId,
                                onTap: () => setState(
                                    () => _selectedAddressId = a.id),
                              ),
                          ],
                        ),
                      ),

                    const SizedBox(height: Sp.lg),

                    // ─── WhatsApp number ─────────────────────────────
                    _SectionHeader(
                      icon: Icons.chat_rounded,
                      title: 'WhatsApp number',
                    ),
                    const SizedBox(height: Sp.sm),
                    Container(
                      padding: const EdgeInsets.all(Sp.md),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(Rd.md),
                        boxShadow: AppShadows.card,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'We will contact you on WhatsApp about delays or '
                            'delivery time confirmation.',
                            style: AppTextStyles.caption,
                          ),
                          const SizedBox(height: Sp.sm),
                          TextField(
                            controller: _whatsappCtrl,
                            keyboardType: TextInputType.phone,
                            decoration: const InputDecoration(
                              hintText: '06 12 34 56 78',
                              prefixIcon: Icon(
                                Icons.chat_rounded,
                                color: Color(0xFF25D366),
                                size: 20,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: Sp.lg),

                    // ─── Delivery option ─────────────────────────────
                    _SectionHeader(
                      icon: Icons.local_shipping_outlined,
                      title: 'Delivery option',
                    ),
                    const SizedBox(height: Sp.sm),
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(Rd.md),
                        boxShadow: AppShadows.card,
                      ),
                      child: Column(
                        children: [
                          // Standard — fixed price, always available
                          _DeliveryOptionTile(
                            option: DeliveryOption.standard,
                            label: 'Standard Parcel Delivery',
                            eta:
                                '5–7 days · €${deliveryCfg.damageCompensation.toStringAsFixed(0)} compensation if damaged',
                            priceLabel:
                                '€ ${deliveryCfg.standardPrice.toStringAsFixed(2)}',
                            selected: _delivery == DeliveryOption.standard,
                            onTap: () => setState(
                                () => _delivery = DeliveryOption.standard),
                          ),
                          const Padding(
                            padding: EdgeInsets.only(left: 56),
                            child: Divider(height: 1),
                          ),
                          // Express — fixed price, always available
                          _DeliveryOptionTile(
                            option: DeliveryOption.express,
                            label: 'Express Parcel Delivery',
                            eta:
                                '2–3 days · €${deliveryCfg.damageCompensation.toStringAsFixed(0)} compensation if damaged',
                            priceLabel:
                                '€ ${deliveryCfg.expressPrice.toStringAsFixed(2)}',
                            selected: _delivery == DeliveryOption.express,
                            onTap: () => setState(
                                () => _delivery = DeliveryOption.express),
                          ),
                          const Padding(
                            padding: EdgeInsets.only(left: 56),
                            child: Divider(height: 1),
                          ),
                          // Home Delivery — distance-based, disabled when
                          // the chosen address has no geocoded coords.
                          _DeliveryOptionTile(
                            option: DeliveryOption.home,
                            label: 'Home Delivery',
                            eta: _etaSubtitle(
                              etaLabel: '2–4 days',
                              addressLocated: homeAvailable,
                              distanceKm: distanceKm,
                              cfg: deliveryCfg,
                            ),
                            extraNote:
                                'Free within ${deliveryCfg.homeFreeRadiusKm.toStringAsFixed(0)} km of the store',
                            priceLabel: !homeAvailable
                                ? '—'
                                : (distanceKm <=
                                        deliveryCfg.homeFreeRadiusKm
                                    ? 'Free'
                                    : '€ ${deliveryCfg.feeFor(DeliveryOption.home, distanceKm: distanceKm).toStringAsFixed(2)}'),
                            selected: _delivery == DeliveryOption.home,
                            disabled: !homeAvailable,
                            onTap: () => _onPickHome(homeAvailable),
                          ),
                        ],
                      ),
                    ),

                    // Quick-call notice — shown for all three delivery
                    // options. Home Delivery additionally has the tiny
                    // green "Free within N km" caption inside its tile.
                    const SizedBox(height: Sp.sm),
                    Container(
                      padding: const EdgeInsets.all(Sp.md),
                      decoration: BoxDecoration(
                        color: AppColors.goldPale,
                        borderRadius: BorderRadius.circular(Rd.md),
                        border: Border.all(
                          color: AppColors.gold.withAlpha(80),
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.phone_in_talk_outlined,
                            color: AppColors.goldDark,
                            size: 20,
                          ),
                          const SizedBox(width: Sp.sm),
                          Expanded(
                            child: Text(
                              'We will give you a quick phone call to '
                              'confirm details before accepting your '
                              'order. Please make sure your phone '
                              'number is reachable.',
                              style: AppTextStyles.caption.copyWith(
                                color: AppColors.goldDark,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: Sp.lg),

                    // ─── Order summary ────────────────────────────────
                    _SectionHeader(
                      icon: Icons.receipt_long_outlined,
                      title: 'Order summary',
                    ),
                    const SizedBox(height: Sp.sm),
                    Container(
                      padding: const EdgeInsets.all(Sp.md),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(Rd.md),
                        boxShadow: AppShadows.card,
                      ),
                      child: Column(
                        children: [
                          for (final i in items)
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(vertical: 6),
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
                                    style: AppTextStyles.body,
                                  ),
                                ],
                              ),
                            ),
                          const Divider(),
                          _SummaryRow(
                            label: 'Subtotal',
                            value: subtotal,
                          ),
                          const SizedBox(height: 6),
                          _SummaryRow(
                            label: () {
                              final base = switch (_delivery) {
                                DeliveryOption.standard =>
                                  'Standard Parcel Delivery',
                                DeliveryOption.express =>
                                  'Express Parcel Delivery',
                                DeliveryOption.home => 'Home Delivery',
                              };
                              // Only Home Delivery surfaces the distance —
                              // the parcel options are flat-rate.
                              if (_delivery == DeliveryOption.home &&
                                  distanceKm != null) {
                                return '$base (${distanceKm.toStringAsFixed(1)} km)';
                              }
                              return base;
                            }(),
                            value: deliveryFee,
                          ),
                          const SizedBox(height: 6),
                          _SummaryRow(
                            label:
                                'VAT (${(deliveryCfg.vatRate * 100).toStringAsFixed(1)}%)',
                            value: vat,
                          ),
                          const Divider(),
                          Row(
                            children: [
                              Text('Total', style: AppTextStyles.titleMd),
                              const Spacer(),
                              Text(
                                '€ ${grand.toStringAsFixed(2)}',
                                style: AppTextStyles.priceLg,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: Sp.lg),

                    // ─── Payment method ──────────────────────────────
                    _SectionHeader(
                      icon: Icons.payments_outlined,
                      title: 'Payment method',
                    ),
                    const SizedBox(height: Sp.sm),
                    if (paymentCfg.stripeEnabled)
                      _PaymentNoticeCard(
                        icon: Icons.credit_card_rounded,
                        title: 'Card payment',
                        body:
                            'You will be redirected to Stripe to enter your '
                            'card details on the next screen.',
                      )
                    else
                      _PaymentNoticeCard(
                        icon: Icons.payments_outlined,
                        title: 'Cash on delivery',
                        body:
                            'Pay in cash directly to the delivery person when '
                            'your order arrives.',
                      ),
                  ],
                ),
              ),

              // Sticky CTA
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border(
                      top: BorderSide(color: AppColors.divider)),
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
                  child: ElevatedButton(
                    onPressed: (chosen == null ||
                            chosen.id.isEmpty ||
                            items.isEmpty ||
                            _placing)
                        ? null
                        : () => _place(
                              addr: chosen,
                              deliveryCfg: deliveryCfg,
                              paymentCfg: paymentCfg,
                              method: method,
                              deliveryFee: deliveryFee,
                              distanceKm: distanceKm,
                            ),
                    child: _placing
                        ? const SizedBox(
                            height: 20,
                            width: 20,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white),
                          )
                        : Text(
                            paymentCfg.stripeEnabled
                                ? 'Pay € ${grand.toStringAsFixed(2)}'
                                : 'Place order — € ${grand.toStringAsFixed(2)}',
                          ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

// ─── Sub-widgets ────────────────────────────────────────────────────────

class _LoggedOutScaffold extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Checkout')),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(Sp.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.lock_outline_rounded,
                  size: 72, color: AppColors.divider),
              const SizedBox(height: Sp.lg),
              Text('Sign in required', style: AppTextStyles.titleLg),
              const SizedBox(height: Sp.sm),
              Text(
                'Please log in to place an order',
                style: AppTextStyles.bodySecondary,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: Sp.xl),
              ElevatedButton(
                onPressed: () => context.push('/login'),
                child: const Text('Log in'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _EmptyAddressesCard extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(Sp.md),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(Rd.md),
        boxShadow: AppShadows.card,
      ),
      child: Column(
        children: [
          const Icon(Icons.location_off_outlined,
              size: 40, color: AppColors.divider),
          const SizedBox(height: Sp.sm),
          Text('No saved addresses', style: AppTextStyles.titleSm),
          const SizedBox(height: Sp.md),
          OutlinedButton.icon(
            icon: const Icon(Icons.add_location_alt_outlined),
            label: const Text('Add delivery address'),
            onPressed: () => context.push('/addresses/new'),
          ),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.icon, required this.title});
  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: AppColors.goldDark),
        const SizedBox(width: 6),
        Text(title, style: AppTextStyles.titleMd),
      ],
    );
  }
}

class _AddressOption extends StatelessWidget {
  const _AddressOption({
    required this.address,
    required this.selected,
    required this.onTap,
  });

  final DeliveryAddress address;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(Rd.md),
      child: Padding(
        padding: const EdgeInsets.symmetric(
            horizontal: Sp.md, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected ? AppColors.gold : AppColors.divider,
                  width: selected ? 6 : 2,
                ),
              ),
            ),
            const SizedBox(width: Sp.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    address.label.isEmpty
                        ? address.fullName
                        : address.label,
                    style: AppTextStyles.titleSm,
                  ),
                  Text(address.oneLine,
                      style: AppTextStyles.bodySecondary),
                ],
              ),
            ),
            if (address.isDefault)
              Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: AppColors.gold,
                  borderRadius: BorderRadius.circular(Rd.full),
                ),
                child: Text(
                  'Default',
                  style: AppTextStyles.badge
                      .copyWith(color: Colors.white, fontSize: 10),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _DeliveryOptionTile extends StatelessWidget {
  const _DeliveryOptionTile({
    required this.option,
    required this.label,
    required this.eta,
    required this.priceLabel,
    required this.selected,
    required this.onTap,
    this.disabled = false,
    this.extraNote,
  });

  final DeliveryOption option;
  final String label;
  final String eta;

  /// Right-side text — usually a formatted euro amount, but can also be
  /// "Free", "—", or empty when the price isn't a fixed value.
  final String priceLabel;
  final bool selected;
  final bool disabled;
  final VoidCallback onTap;

  /// Optional small green line shown below the ETA. Used on Home Delivery
  /// to mention "Free under X km".
  final String? extraNote;

  @override
  Widget build(BuildContext context) {
    final color = disabled ? AppColors.textSecondary : AppColors.textPrimary;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
            horizontal: Sp.md, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 22,
              height: 22,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected ? AppColors.gold : AppColors.divider,
                  width: selected ? 6 : 2,
                ),
              ),
            ),
            const SizedBox(width: Sp.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        label,
                        style: AppTextStyles.titleSm.copyWith(color: color),
                      ),
                      if (option == DeliveryOption.express) ...[
                        const SizedBox(width: 6),
                        _Tag(label: 'FAST', color: AppColors.gold),
                      ],
                      if (option == DeliveryOption.home) ...[
                        const SizedBox(width: 6),
                        _Tag(label: 'HOME', color: AppColors.goldDark),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(eta, style: AppTextStyles.caption),
                  if (extraNote != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      extraNote!,
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.success,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Text(
              priceLabel,
              style: priceLabel == 'Free'
                  ? AppTextStyles.titleSm.copyWith(color: AppColors.success)
                  : AppTextStyles.price,
            ),
          ],
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.label, required this.color});
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(Rd.full),
      ),
      child: Text(
        label,
        style: AppTextStyles.badge.copyWith(
          color: Colors.white,
          fontSize: 9,
        ),
      ),
    );
  }
}

class _SummaryRow extends StatelessWidget {
  const _SummaryRow({required this.label, required this.value});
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

class _PaymentNoticeCard extends StatelessWidget {
  const _PaymentNoticeCard({
    required this.icon,
    required this.title,
    required this.body,
  });
  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(Sp.md),
      decoration: BoxDecoration(
        color: AppColors.goldPale,
        borderRadius: BorderRadius.circular(Rd.md),
        border: Border.all(color: AppColors.gold.withAlpha(80)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: AppColors.goldDark, size: 22),
          const SizedBox(width: Sp.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: AppTextStyles.titleSm),
                const SizedBox(height: 4),
                Text(body, style: AppTextStyles.caption),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
