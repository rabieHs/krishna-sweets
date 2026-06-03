import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/services/contact_info_service.dart';
import '../../../shared/services/qr_config_service.dart';

class ContactScreen extends ConsumerWidget {
  const ContactScreen({super.key});

  // Krishna Sweets — 193 Rue du Faubourg Saint-Denis, 75010 Paris.
  // Approximate coordinate (Gare du Nord neighborhood).
  static final _store = LatLng(48.8810, 2.3550);
  static const _website = 'https://krishnasweetsparis.com';
  static const _address = '193 Rue Du Faubourg Saint-Denis, 75010';
  static const _city = 'Paris';
  static const _neighborhood = 'Gare du Nord';
  static const _hours = '9 AM – 9 PM';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final contact = ref.watch(contactInfoStreamProvider);
    final email = contact.value?.email ?? '';
    final phones = contact.value?.phones ?? const <String>[];

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Contact')),
      body: ListView(
        padding: const EdgeInsets.all(Sp.md),
        children: [
          const _HeroCard(),
          const SizedBox(height: Sp.lg),

          // ─── Map ────────────────────────────────────────────────────
          _SectionTitle(icon: Icons.map_outlined, label: 'Find us'),
          const SizedBox(height: Sp.sm),
          _MapCard(location: _store),
          const SizedBox(height: Sp.sm),
          _LocationRow(
            address: _address,
            city: _city,
            neighborhood: _neighborhood,
            hours: _hours,
            onDirections: () => _openInMaps(_store),
          ),

          const SizedBox(height: Sp.lg),

          // ─── Inquiry form ───────────────────────────────────────────
          _SectionTitle(
              icon: Icons.mail_outline_rounded, label: 'Send us a message'),
          const SizedBox(height: Sp.sm),
          _InquiryForm(toEmail: email),

          const SizedBox(height: Sp.lg),

          // ─── Contact options ────────────────────────────────────────
          _SectionTitle(
              icon: Icons.support_agent_outlined, label: 'Get in touch'),
          const SizedBox(height: Sp.sm),
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(Rd.md),
              boxShadow: AppShadows.card,
            ),
            child: Column(
              children: [
                for (var i = 0; i < phones.length; i++)
                  _ContactTile(
                    icon: Icons.phone_outlined,
                    iconBg: const Color(0xFFE8F5E9),
                    iconColor: const Color(0xFF2E7D32),
                    label: 'Call us',
                    value: phones[i],
                    onTap: () => launchUrl(
                      Uri.parse(
                        'tel:${_telE164(phones[i])}',
                      ),
                    ),
                    showDivider: true,
                  ),
                if (email.isNotEmpty)
                  _ContactTile(
                    icon: Icons.email_outlined,
                    iconBg: const Color(0xFFE3F2FD),
                    iconColor: const Color(0xFF1565C0),
                    label: 'Email us',
                    value: email,
                    onTap: () => launchUrl(Uri.parse('mailto:$email')),
                    showDivider: true,
                  ),
                _ContactTile(
                  icon: Icons.language_outlined,
                  iconBg: AppColors.goldPale,
                  iconColor: AppColors.goldDark,
                  label: 'Website',
                  value: 'krishnasweetsparis.com',
                  onTap: () => launchUrl(
                    Uri.parse(_website),
                    mode: LaunchMode.externalApplication,
                  ),
                  showDivider: false,
                ),
              ],
            ),
          ),

          const SizedBox(height: Sp.lg),

          // ─── QR card ────────────────────────────────────────────────
          _QrCard(),

          const SizedBox(height: Sp.lg),
        ],
      ),
    );
  }

  /// Build a `+33XXXXXXXXX` tel-URI from a French local format like
  /// `06 98 78 15 41`. Falls back to digits-only if the prefix doesn't match.
  static String _telE164(String raw) {
    final digits = raw.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.startsWith('0') && digits.length == 10) {
      return '+33${digits.substring(1)}';
    }
    return '+$digits';
  }

  static Future<void> _openInMaps(LatLng pos) async {
    final uri = Uri.parse(
      'https://www.openstreetmap.org/?mlat=${pos.latitude}&mlon=${pos.longitude}#map=18/${pos.latitude}/${pos.longitude}',
    );
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }
}

// ─── Hero card ───────────────────────────────────────────────────────────
class _HeroCard extends StatelessWidget {
  const _HeroCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(Sp.lg),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.goldDark, AppColors.gold, AppColors.goldLight],
        ),
        borderRadius: BorderRadius.circular(Rd.lg),
        boxShadow: AppShadows.raised,
      ),
      child: Row(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: AppColors.navy,
              shape: BoxShape.circle,
              border: Border.all(color: Colors.white, width: 2),
            ),
            child: const Icon(
              Icons.storefront_rounded,
              color: AppColors.gold,
              size: 26,
            ),
          ),
          const SizedBox(width: Sp.md),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Krishna Sweets & Snacks',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Visit us for divine taste and high-quality\nfood crafted with traditional methods.',
                  style: TextStyle(
                      color: Colors.white, fontSize: 12, height: 1.4),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Section title ───────────────────────────────────────────────────────
class _SectionTitle extends StatelessWidget {
  const _SectionTitle({required this.icon, required this.label});
  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 18, color: AppColors.goldDark),
        const SizedBox(width: 6),
        Text(label, style: AppTextStyles.titleLg),
      ],
    );
  }
}

// ─── Map card (OpenStreetMap via flutter_map) ────────────────────────────
class _MapCard extends StatelessWidget {
  const _MapCard({required this.location});
  final LatLng location;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 220,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(Rd.md),
        boxShadow: AppShadows.card,
      ),
      clipBehavior: Clip.antiAlias,
      child: FlutterMap(
        options: MapOptions(
          initialCenter: location,
          initialZoom: 16,
          minZoom: 3,
          maxZoom: 19,
          interactionOptions: const InteractionOptions(
            // Disable rotation to keep markers upright.
            flags: InteractiveFlag.pinchZoom |
                InteractiveFlag.drag |
                InteractiveFlag.doubleTapZoom,
          ),
        ),
        children: [
          TileLayer(
            urlTemplate:
                'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'com.krishnasweets.app',
          ),
          MarkerLayer(
            markers: [
              Marker(
                point: location,
                width: 44,
                height: 54,
                alignment: Alignment.topCenter,
                child: const _PinIcon(),
              ),
            ],
          ),
          // OpenStreetMap attribution (required by their tile usage policy).
          const Align(
            alignment: Alignment.bottomRight,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 6, vertical: 2),
              child: Text(
                '© OpenStreetMap',
                style: TextStyle(
                  fontSize: 9,
                  color: Colors.black87,
                  shadows: [
                    Shadow(color: Colors.white, blurRadius: 4),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PinIcon extends StatelessWidget {
  const _PinIcon();

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: AppColors.gold,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 3),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withAlpha(80),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: const Icon(
            Icons.storefront_rounded,
            color: Colors.white,
            size: 18,
          ),
        ),
        // Pin tail
        ClipPath(
          clipper: _TriangleClipper(),
          child: Container(
            width: 12,
            height: 10,
            color: Colors.white,
          ),
        ),
      ],
    );
  }
}

class _TriangleClipper extends CustomClipper<ui.Path> {
  @override
  ui.Path getClip(Size size) => ui.Path()
    ..moveTo(0, 0)
    ..lineTo(size.width, 0)
    ..lineTo(size.width / 2, size.height)
    ..close();

  @override
  bool shouldReclip(CustomClipper<ui.Path> oldClipper) => false;
}

// ─── Inquiry form ────────────────────────────────────────────────────────
class _InquiryForm extends StatefulWidget {
  const _InquiryForm({required this.toEmail});
  final String toEmail;

  @override
  State<_InquiryForm> createState() => _InquiryFormState();
}

class _InquiryFormState extends State<_InquiryForm> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _message = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _message.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _busy = true);

    // Compose a mailto link — opens the user's mail app with everything
    // pre-filled. No backend needed.
    final subject = Uri.encodeComponent(
      'Inquiry from ${_name.text.trim()}',
    );
    final body = Uri.encodeComponent(
      'Name: ${_name.text.trim()}\n'
      'Email: ${_email.text.trim()}\n\n'
      '${_message.text.trim()}',
    );
    final uri = Uri.parse(
      'mailto:${widget.toEmail}?subject=$subject&body=$body',
    );

    try {
      final ok = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!ok && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('No mail app found on this device.'),
          ),
        );
      } else if (mounted) {
        _name.clear();
        _email.clear();
        _message.clear();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Opening your mail app…')),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(Sp.md),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(Rd.md),
        boxShadow: AppShadows.card,
      ),
      child: Form(
        key: _formKey,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Your Name', style: AppTextStyles.caption),
            const SizedBox(height: 6),
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                hintText: 'Enter your name',
                prefixIcon: Icon(Icons.person_outline_rounded, size: 20),
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Required' : null,
            ),
            const SizedBox(height: 12),

            Text('Your Email', style: AppTextStyles.caption),
            const SizedBox(height: 6),
            TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                hintText: 'Enter your email address',
                prefixIcon: Icon(Icons.email_outlined, size: 20),
              ),
              validator: (v) {
                final s = v?.trim() ?? '';
                if (s.isEmpty) return 'Required';
                if (!s.contains('@') || !s.contains('.')) {
                  return 'Enter a valid email';
                }
                return null;
              },
            ),
            const SizedBox(height: 12),

            Text('Your Message', style: AppTextStyles.caption),
            const SizedBox(height: 6),
            TextFormField(
              controller: _message,
              minLines: 4,
              maxLines: 6,
              decoration: const InputDecoration(
                hintText: 'Type your message here',
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Required' : null,
            ),
            const SizedBox(height: Sp.md),

            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                onPressed: _busy ? null : _submit,
                icon: _busy
                    ? const SizedBox(
                        height: 18,
                        width: 18,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.send_rounded, size: 18),
                label: const Text('Submit your inquiry'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Location row (address + hours + directions) ─────────────────────────
class _LocationRow extends StatelessWidget {
  const _LocationRow({
    required this.address,
    required this.city,
    required this.neighborhood,
    required this.hours,
    required this.onDirections,
  });

  final String address;
  final String city;
  final String neighborhood;
  final String hours;
  final VoidCallback onDirections;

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
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.location_on_outlined,
                  size: 18, color: AppColors.goldDark),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Address', style: AppTextStyles.caption),
                    const SizedBox(height: 2),
                    Text(address, style: AppTextStyles.titleSm),
                    Text(
                      '$city, $neighborhood',
                      style: AppTextStyles.titleSm,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.access_time_rounded,
                  size: 18, color: AppColors.goldDark),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Hours', style: AppTextStyles.caption),
                    const SizedBox(height: 2),
                    Text(hours, style: AppTextStyles.titleSm),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: Sp.sm),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: onDirections,
              icon: const Icon(Icons.directions_rounded, size: 18),
              label: const Text('Open in maps'),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Contact tile ────────────────────────────────────────────────────────
class _ContactTile extends StatelessWidget {
  const _ContactTile({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.onTap,
    required this.showDivider,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String label;
  final String value;
  final VoidCallback onTap;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(Rd.md),
          child: Padding(
            padding:
                const EdgeInsets.symmetric(horizontal: Sp.md, vertical: 14),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: iconBg,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, color: iconColor, size: 20),
                ),
                const SizedBox(width: Sp.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(label, style: AppTextStyles.caption),
                      const SizedBox(height: 2),
                      Text(value, style: AppTextStyles.titleSm),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded,
                    size: 20, color: AppColors.textSecondary),
              ],
            ),
          ),
        ),
        if (showDivider)
          const Padding(
            padding: EdgeInsets.only(left: 72),
            child: Divider(height: 1),
          ),
      ],
    );
  }
}

// ─── QR card ─────────────────────────────────────────────────────────────
class _QrCard extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final remoteUrl = ref.watch(qrConfigStreamProvider).value?.imageUrl;

    return Container(
      padding: const EdgeInsets.all(Sp.md),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(Rd.md),
        boxShadow: AppShadows.card,
        border: Border.all(color: AppColors.goldPale, width: 1.5),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(Rd.sm),
              border: Border.all(color: AppColors.divider),
            ),
            child: SizedBox(
              width: 96,
              height: 96,
              child: (remoteUrl != null && remoteUrl.isNotEmpty)
                  ? CachedNetworkImage(
                      imageUrl: remoteUrl,
                      fit: BoxFit.contain,
                      placeholder: (_, _) => Image.asset(
                        'assets/images/qr.png',
                        fit: BoxFit.contain,
                      ),
                      errorWidget: (_, _, _) => Image.asset(
                        'assets/images/qr.png',
                        fit: BoxFit.contain,
                      ),
                    )
                  : Image.asset(
                      'assets/images/qr.png',
                      fit: BoxFit.contain,
                    ),
            ),
          ),
          const SizedBox(width: Sp.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Scan to visit',
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.goldDark,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 1.2,
                  ),
                ),
                const SizedBox(height: 4),
                Text('Our website', style: AppTextStyles.titleMd),
                const SizedBox(height: 2),
                Text(
                  'Scan with your phone camera to open\nkrishnasweetsparis.com',
                  style: AppTextStyles.bodySecondary.copyWith(fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
