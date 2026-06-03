import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import 'admin_guard.dart';

class AdminDashboardScreen extends StatelessWidget {
  const AdminDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return AdminGuard(
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(
          title: const Text('Admin Panel'),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: Sp.md),
              child: Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.navy,
                  borderRadius: BorderRadius.circular(Rd.full),
                ),
                child: Text(
                  'Admin',
                  style: AppTextStyles.badge.copyWith(
                    color: Colors.white,
                    fontSize: 11,
                  ),
                ),
              ),
            ),
          ],
        ),
        body: ListView(
          padding: const EdgeInsets.all(Sp.md),
          children: [
            // Welcome banner
            Container(
              padding: const EdgeInsets.all(Sp.md),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [
                    AppColors.goldDark,
                    AppColors.gold,
                    AppColors.goldLight,
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(Rd.lg),
                boxShadow: AppShadows.raised,
              ),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: Colors.white.withAlpha(60),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                    child: const Icon(
                      Icons.dashboard_outlined,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: Sp.md),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Welcome back',
                        style: AppTextStyles.caption
                            .copyWith(color: Colors.white),
                      ),
                      Text(
                        'Krishna Admin',
                        style: AppTextStyles.titleMd
                            .copyWith(color: Colors.white),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            const SizedBox(height: Sp.lg),
            Text('Manage', style: AppTextStyles.titleLg),
            const SizedBox(height: Sp.md),

            // Action cards
            _AdminCard(
              icon: Icons.inventory_2_outlined,
              iconColor: const Color(0xFF1565C0),
              iconBg: const Color(0xFFE3F2FD),
              title: 'Products',
              subtitle: 'Add, edit and manage products',
              onTap: () => context.push('/admin/products'),
            ),
            const SizedBox(height: 10),
            _AdminCard(
              icon: Icons.category_outlined,
              iconColor: const Color(0xFF7B1FA2),
              iconBg: const Color(0xFFF3E5F5),
              title: 'Categories',
              subtitle: 'Manage product categories',
              onTap: () => context.push('/admin/categories'),
            ),
            const SizedBox(height: 10),
            _AdminCard(
              icon: Icons.view_carousel_outlined,
              iconColor: AppColors.goldDark,
              iconBg: AppColors.goldPale,
              title: 'Home Banners',
              subtitle: 'Manage carousel slides on the home page',
              onTap: () => context.push('/admin/banners'),
            ),
            const SizedBox(height: 10),
            _AdminCard(
              icon: Icons.receipt_long_outlined,
              iconColor: const Color(0xFF2E7D32),
              iconBg: const Color(0xFFE8F5E9),
              title: 'Orders',
              subtitle: 'View and update order statuses',
              onTap: () => context.push('/admin/orders'),
            ),
            const SizedBox(height: 10),
            _AdminCard(
              icon: Icons.contact_mail_outlined,
              iconColor: const Color(0xFFC2185B),
              iconBg: const Color(0xFFFCE4EC),
              title: 'Contact info',
              subtitle: 'Update email and phone numbers shown publicly',
              onTap: () => context.push('/admin/contact'),
            ),
            const SizedBox(height: 10),
            _AdminCard(
              icon: Icons.local_shipping_outlined,
              iconColor: const Color(0xFFE65100),
              iconBg: const Color(0xFFFFF3E0),
              title: 'Delivery & VAT',
              subtitle: 'Set Standard / Express prices and VAT rate',
              onTap: () => context.push('/admin/delivery'),
            ),
            const SizedBox(height: 10),
            _AdminCard(
              icon: Icons.credit_card_rounded,
              iconColor: const Color(0xFF00838F),
              iconBg: const Color(0xFFE0F7FA),
              title: 'Payments',
              subtitle: 'Toggle Stripe card payment on/off',
              onTap: () => context.push('/admin/payments'),
            ),
            const SizedBox(height: 10),
            _AdminCard(
              icon: Icons.image_outlined,
              iconColor: const Color(0xFF6A1B9A),
              iconBg: const Color(0xFFEDE7F6),
              title: 'Splash image',
              subtitle: 'Change the welcome screen image',
              onTap: () => context.push('/admin/splash'),
            ),
            const SizedBox(height: 10),
            _AdminCard(
              icon: Icons.qr_code_2_rounded,
              iconColor: const Color(0xFF455A64),
              iconBg: const Color(0xFFECEFF1),
              title: 'QR code',
              subtitle: 'Update the QR shown on the Contact page',
              onTap: () => context.push('/admin/qr'),
            ),
          ],
        ),
      ),
    );
  }
}

class _AdminCard extends StatelessWidget {
  const _AdminCard({
    required this.icon,
    required this.iconColor,
    required this.iconBg,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final Color iconBg;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(Sp.md),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(Rd.md),
          boxShadow: AppShadows.card,
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: iconColor, size: 24),
            ),
            const SizedBox(width: Sp.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: AppTextStyles.titleSm),
                  const SizedBox(height: 2),
                  Text(subtitle, style: AppTextStyles.caption),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded,
                color: AppColors.textSecondary),
          ],
        ),
      ),
    );
  }
}
