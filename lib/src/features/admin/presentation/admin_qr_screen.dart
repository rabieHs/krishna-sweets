import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/logging/app_logger.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/services/qr_config_service.dart';
import 'admin_guard.dart';

class AdminQrScreen extends ConsumerStatefulWidget {
  const AdminQrScreen({super.key});

  @override
  ConsumerState<AdminQrScreen> createState() => _AdminQrScreenState();
}

class _AdminQrScreenState extends ConsumerState<AdminQrScreen> {
  bool _busy = false;

  Future<void> _pickAndUpload() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 100, // QR codes need to stay sharp — no compression.
      maxWidth: 1500,
    );
    if (picked == null) return;

    setState(() => _busy = true);
    try {
      final svc = ref.read(qrConfigServiceProvider);
      final url = await svc.uploadImage(File(picked.path));
      await svc.setImage(url);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('QR code updated')),
        );
      }
    } catch (e, s) {
      AppLogger.error(
        'admin.qrUpload',
        error: e,
        stack: s,
        context: {'localPath': picked.path},
      );
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _resetToDefault() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset QR code?'),
        content: const Text(
          'The Contact page will fall back to the bundled default QR.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Reset',
              style: TextStyle(color: AppColors.error),
            ),
          ),
        ],
      ),
    );
    if (ok != true) return;

    setState(() => _busy = true);
    try {
      await ref.read(qrConfigServiceProvider).setImage(null);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('QR code reset to default')),
        );
      }
    } catch (e, s) {
      AppLogger.error('admin.qrReset', error: e, stack: s);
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
    final async = ref.watch(qrConfigStreamProvider);

    return AdminGuard(
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(title: const Text('QR code')),
        body: async.when(
          loading: () => const Center(
              child: CircularProgressIndicator(strokeWidth: 2)),
          error: (e, _) => Center(child: Text('$e')),
          data: (cfg) {
            final url = cfg.imageUrl;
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
                          'Shown on the Contact page so customers can scan to '
                          'open your website / page.',
                          style: AppTextStyles.caption
                              .copyWith(color: AppColors.goldDark),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: Sp.lg),

                Text('Current QR code', style: AppTextStyles.titleMd),
                const SizedBox(height: Sp.sm),
                Center(
                  child: Container(
                    width: 240,
                    height: 240,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(Rd.md),
                      boxShadow: AppShadows.card,
                      border: Border.all(color: AppColors.divider),
                    ),
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (url != null && url.isNotEmpty)
                          CachedNetworkImage(
                            imageUrl: url,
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
                        else
                          Image.asset(
                            'assets/images/qr.png',
                            fit: BoxFit.contain,
                          ),
                        if (url == null || url.isEmpty)
                          Positioned(
                            top: 6,
                            right: 6,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.black.withAlpha(150),
                                borderRadius:
                                    BorderRadius.circular(Rd.full),
                              ),
                              child: const Text(
                                'DEFAULT',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 9,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: 1.2,
                                ),
                              ),
                            ),
                          ),
                        if (_busy)
                          Container(
                            color: Colors.black54,
                            child: const Center(
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: Sp.lg),

                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton.icon(
                    onPressed: _busy ? null : _pickAndUpload,
                    icon: const Icon(Icons.upload_rounded, size: 18),
                    label: Text(
                      url == null || url.isEmpty
                          ? 'Upload QR code'
                          : 'Replace QR code',
                    ),
                  ),
                ),
                if (url != null && url.isNotEmpty) ...[
                  const SizedBox(height: Sp.sm),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: OutlinedButton.icon(
                      onPressed: _busy ? null : _resetToDefault,
                      icon: const Icon(
                        Icons.restart_alt_rounded,
                        size: 18,
                        color: AppColors.error,
                      ),
                      label: const Text(
                        'Reset to default',
                        style: TextStyle(color: AppColors.error),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: AppColors.error),
                      ),
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}
