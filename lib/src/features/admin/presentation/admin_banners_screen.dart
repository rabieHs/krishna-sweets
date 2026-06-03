import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/logging/app_logger.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/models/banner.dart';
import '../../../shared/services/banner_service.dart';
import 'admin_guard.dart';

class AdminBannersScreen extends ConsumerWidget {
  const AdminBannersScreen({super.key});

  Future<void> _openSheet(
    BuildContext context, {
    HomeBanner? initial,
  }) async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(Rd.xl)),
      ),
      builder: (_) => _BannerSheet(initial: initial),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(adminBannersStreamProvider);
    return AdminGuard(
      child: Scaffold(
        backgroundColor: AppColors.background,
        appBar: AppBar(title: const Text('Home Banners')),
        floatingActionButton: FloatingActionButton.extended(
          backgroundColor: AppColors.gold,
          foregroundColor: Colors.white,
          onPressed: () => _openSheet(context),
          icon: const Icon(Icons.add_rounded),
          label: const Text('Add banner'),
        ),
        body: async.when(
          loading: () => const Center(
              child: CircularProgressIndicator(strokeWidth: 2)),
          error: (e, _) => Center(child: Text('$e')),
          data: (list) {
            if (list.isEmpty) {
              return Center(
                child: Padding(
                  padding: const EdgeInsets.all(Sp.xl),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.image_outlined,
                          size: 72, color: AppColors.divider),
                      const SizedBox(height: Sp.lg),
                      Text('No banners yet', style: AppTextStyles.titleLg),
                      const SizedBox(height: Sp.sm),
                      Text(
                        'Add at least one banner to populate the home page carousel.',
                        textAlign: TextAlign.center,
                        style: AppTextStyles.bodySecondary,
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
              itemBuilder: (_, i) => _BannerTile(
                banner: list[i],
                onEdit: () => _openSheet(context, initial: list[i]),
                onDelete: () async {
                  final ok = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Delete banner?'),
                      content: const Text(
                          'This will permanently remove the banner.'),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: const Text('Cancel'),
                        ),
                        TextButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: const Text('Delete',
                              style: TextStyle(color: AppColors.error)),
                        ),
                      ],
                    ),
                  );
                  if (ok == true) {
                    await ref
                        .read(bannerServiceProvider)
                        .delete(list[i].id);
                  }
                },
                onToggleActive: (active) async {
                  await ref.read(bannerServiceProvider).upsert(
                        HomeBanner(
                          id: list[i].id,
                          imageUrl: list[i].imageUrl,
                          titleEn: list[i].titleEn,
                          titleFr: list[i].titleFr,
                          subtitleEn: list[i].subtitleEn,
                          subtitleFr: list[i].subtitleFr,
                          order: list[i].order,
                          active: active,
                        ),
                      );
                },
              ),
            );
          },
        ),
      ),
    );
  }
}

class _BannerTile extends StatelessWidget {
  const _BannerTile({
    required this.banner,
    required this.onEdit,
    required this.onDelete,
    required this.onToggleActive,
  });

  final HomeBanner banner;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final ValueChanged<bool> onToggleActive;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(Rd.md),
        boxShadow: AppShadows.card,
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AspectRatio(
            aspectRatio: 16 / 9,
            child: Stack(
              fit: StackFit.expand,
              children: [
                if (banner.imageUrl.isNotEmpty)
                  CachedNetworkImage(
                    imageUrl: banner.imageUrl,
                    fit: BoxFit.cover,
                    errorWidget: (_, _, _) =>
                        Container(color: AppColors.cream),
                  )
                else
                  Container(color: AppColors.cream),
                if (!banner.active)
                  Container(
                    color: Colors.black54,
                    alignment: Alignment.center,
                    child: const Text(
                      'INACTIVE',
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 2,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(Sp.md),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (banner.titleEn.isNotEmpty)
                  Text(banner.titleEn, style: AppTextStyles.titleSm),
                if (banner.titleFr.isNotEmpty)
                  Text(banner.titleFr,
                      style: AppTextStyles.bodySecondary),
                const SizedBox(height: 6),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.cream,
                        borderRadius: BorderRadius.circular(Rd.full),
                      ),
                      child: Text('Order ${banner.order}',
                          style: AppTextStyles.caption),
                    ),
                  ],
                ),
                const Divider(height: Sp.lg),
                Row(
                  children: [
                    Switch(
                      value: banner.active,
                      onChanged: onToggleActive,
                      activeThumbColor: AppColors.gold,
                    ),
                    const Spacer(),
                    TextButton.icon(
                      onPressed: onEdit,
                      icon: const Icon(Icons.edit_outlined, size: 16),
                      label: const Text('Edit'),
                    ),
                    TextButton.icon(
                      onPressed: onDelete,
                      icon: const Icon(Icons.delete_outline_rounded,
                          size: 16, color: AppColors.error),
                      label: const Text('Delete',
                          style: TextStyle(color: AppColors.error)),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _BannerSheet extends ConsumerStatefulWidget {
  const _BannerSheet({this.initial});
  final HomeBanner? initial;

  @override
  ConsumerState<_BannerSheet> createState() => _BannerSheetState();
}

class _BannerSheetState extends ConsumerState<_BannerSheet> {
  late final _titleEn =
      TextEditingController(text: widget.initial?.titleEn ?? '');
  late final _titleFr =
      TextEditingController(text: widget.initial?.titleFr ?? '');
  late final _subtitleEn =
      TextEditingController(text: widget.initial?.subtitleEn ?? '');
  late final _subtitleFr =
      TextEditingController(text: widget.initial?.subtitleFr ?? '');
  late final _order = TextEditingController(
      text: widget.initial?.order.toString() ?? '0');
  late bool _active = widget.initial?.active ?? true;
  late String? _imageUrl = widget.initial?.imageUrl;
  bool _busy = false;
  bool _uploading = false;

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
      maxWidth: 1920,
    );
    if (picked == null) return;

    setState(() => _uploading = true);
    try {
      final id = widget.initial?.id ??
          'tmp-${DateTime.now().millisecondsSinceEpoch}';
      final url = await ref
          .read(bannerServiceProvider)
          .uploadImage(id, File(picked.path));
      setState(() => _imageUrl = url);
    } catch (e, s) {
      AppLogger.error(
        'admin.uploadBannerImage',
        error: e,
        stack: s,
        context: {
          'bannerId': widget.initial?.id,
          'localPath': picked.path,
        },
      );
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _save() async {
    if (_imageUrl == null || _imageUrl!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please pick a banner image first')),
      );
      return;
    }
    setState(() => _busy = true);
    try {
      final b = HomeBanner(
        id: widget.initial?.id ?? '',
        imageUrl: _imageUrl!,
        titleEn: _titleEn.text.trim(),
        titleFr: _titleFr.text.trim(),
        subtitleEn: _subtitleEn.text.trim().isEmpty
            ? null
            : _subtitleEn.text.trim(),
        subtitleFr: _subtitleFr.text.trim().isEmpty
            ? null
            : _subtitleFr.text.trim(),
        order: int.tryParse(_order.text) ?? 0,
        active: _active,
      );
      await ref.read(bannerServiceProvider).upsert(b);
      if (mounted) Navigator.pop(context);
    } catch (e, s) {
      AppLogger.error(
        'admin.upsertBanner',
        error: e,
        stack: s,
        context: {'id': widget.initial?.id},
      );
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
    final bottom = MediaQuery.of(context).viewInsets.bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(
          Sp.md, Sp.lg, Sp.md, bottom + Sp.lg),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Drag handle
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.divider,
                  borderRadius: BorderRadius.circular(Rd.full),
                ),
              ),
            ),
            const SizedBox(height: Sp.md),

            Text(
              widget.initial == null ? 'New banner' : 'Edit banner',
              style: AppTextStyles.titleLg,
            ),
            const SizedBox(height: Sp.md),

            // Image picker
            GestureDetector(
              onTap: _uploading ? null : _pickImage,
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.cream,
                    borderRadius: BorderRadius.circular(Rd.md),
                    border: Border.all(
                        color: AppColors.divider, width: 1.5),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (_imageUrl != null && _imageUrl!.isNotEmpty)
                        CachedNetworkImage(
                          imageUrl: _imageUrl!,
                          fit: BoxFit.cover,
                          errorWidget: (_, _, _) => const Center(
                            child: Icon(Icons.broken_image_outlined,
                                color: AppColors.goldDark),
                          ),
                        )
                      else
                        const Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.add_photo_alternate_rounded,
                                  size: 40, color: AppColors.goldDark),
                              SizedBox(height: 6),
                              Text('Tap to upload banner image',
                                  style: TextStyle(
                                      color: AppColors.goldDark,
                                      fontWeight: FontWeight.w600)),
                            ],
                          ),
                        ),
                      if (_uploading)
                        Container(
                          color: Colors.black26,
                          child: const Center(
                            child: CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor: AlwaysStoppedAnimation(
                                    Colors.white)),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            if (_imageUrl != null && _imageUrl!.isNotEmpty) ...[
              const SizedBox(height: 6),
              Center(
                child: TextButton.icon(
                  onPressed: _uploading ? null : _pickImage,
                  icon: const Icon(Icons.refresh_rounded, size: 16),
                  label: const Text('Replace image'),
                ),
              ),
            ],
            const SizedBox(height: Sp.md),

            TextField(
              controller: _titleEn,
              decoration: const InputDecoration(
                labelText: 'Title (English)',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _titleFr,
              decoration: const InputDecoration(
                labelText: 'Title (Français)',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _subtitleEn,
              decoration: const InputDecoration(
                labelText: 'Subtitle / tag (EN)',
                hintText: 'e.g. SPECIAL OFFER',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _subtitleFr,
              decoration: const InputDecoration(
                labelText: 'Subtitle / tag (FR)',
                hintText: 'e.g. OFFRE SPÉCIALE',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _order,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Display order',
                helperText: 'Lower number = shown first',
              ),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Active'),
              subtitle: const Text('Inactive banners are hidden from home'),
              value: _active,
              activeThumbColor: AppColors.gold,
              onChanged: (v) => setState(() => _active = v),
            ),
            const SizedBox(height: Sp.md),
            SizedBox(
              width: double.infinity,
              height: 52,
              child: ElevatedButton(
                onPressed: _busy ? null : _save,
                child: _busy
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : const Text('Save banner'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
