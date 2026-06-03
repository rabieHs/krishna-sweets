import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/logging/app_logger.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/models/category.dart';
import '../../../shared/services/admin_catalog_service.dart';
import '../../../shared/services/storage_service.dart';
import 'admin_guard.dart';

class AdminCategoriesScreen extends ConsumerWidget {
  const AdminCategoriesScreen({super.key});

  Future<void> _openSheet(
    BuildContext context,
    WidgetRef ref, {
    ProductCategory? initial,
  }) async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => _CategorySheet(initial: initial),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(adminCategoriesStreamProvider);
    return AdminGuard(
      child: Scaffold(
        appBar: AppBar(title: const Text('Categories')),
        floatingActionButton: FloatingActionButton.extended(
          backgroundColor: AppColors.navy,
          foregroundColor: Colors.white,
          onPressed: () => _openSheet(context, ref),
          icon: const Icon(Icons.add),
          label: const Text('Add'),
        ),
        body: async.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('$e')),
          data: (list) {
            if (list.isEmpty) {
              return const Center(
                child: Padding(
                  padding: EdgeInsets.all(24),
                  child: Text('No categories. Add the first one.'),
                ),
              );
            }
            return ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: list.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (_, i) {
                final c = list[i];
                return Card(
                  child: ListTile(
                    leading: ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: SizedBox(
                        width: 48,
                        height: 48,
                        child: (c.imageUrl != null && c.imageUrl!.isNotEmpty)
                            ? CachedNetworkImage(
                                imageUrl: c.imageUrl!,
                                fit: BoxFit.cover,
                                errorWidget: (_, _, _) => Container(
                                  color: AppColors.cream,
                                  child: const Icon(
                                    Icons.category_outlined,
                                    color: AppColors.navy,
                                  ),
                                ),
                              )
                            : Container(
                                color: AppColors.cream,
                                child: const Icon(
                                  Icons.category_outlined,
                                  color: AppColors.navy,
                                ),
                              ),
                      ),
                    ),
                    title: Text(
                      c.nameEn,
                      style:
                          const TextStyle(fontWeight: FontWeight.w600),
                    ),
                    subtitle: Text('${c.nameFr} · order ${c.order}'),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          icon: const Icon(Icons.edit_outlined),
                          onPressed: () =>
                              _openSheet(context, ref, initial: c),
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.delete_outline,
                            color: AppColors.error,
                          ),
                          onPressed: () async {
                            final ok = await showDialog<bool>(
                              context: context,
                              builder: (ctx) => AlertDialog(
                                title: const Text('Delete category?'),
                                content: Text(
                                  '"${c.nameEn}" will be removed. '
                                  'Existing products keep their '
                                  'categoryId — reassign them before '
                                  'deleting.',
                                ),
                                actions: [
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.pop(ctx, false),
                                    child: const Text('Cancel'),
                                  ),
                                  TextButton(
                                    onPressed: () =>
                                        Navigator.pop(ctx, true),
                                    child: const Text(
                                      'Delete',
                                      style: TextStyle(
                                        color: AppColors.error,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                            if (ok == true) {
                              await ref
                                  .read(adminCatalogServiceProvider)
                                  .deleteCategory(c.id);
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}

class _CategorySheet extends ConsumerStatefulWidget {
  const _CategorySheet({this.initial});
  final ProductCategory? initial;

  @override
  ConsumerState<_CategorySheet> createState() => _CategorySheetState();
}

class _CategorySheetState extends ConsumerState<_CategorySheet> {
  late final _nameEn =
      TextEditingController(text: widget.initial?.nameEn ?? '');
  late final _nameFr =
      TextEditingController(text: widget.initial?.nameFr ?? '');
  late final _order = TextEditingController(
    text: widget.initial?.order.toString() ?? '0',
  );
  late bool _active = widget.initial?.active ?? true;
  late String? _imageUrl = widget.initial?.imageUrl;
  bool _busy = false;
  bool _uploading = false;

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
      maxWidth: 1600,
    );
    if (picked == null) return;

    setState(() => _uploading = true);
    try {
      // Use the existing category id when editing; otherwise a stable temp id
      // so the first upload groups with the final doc after save.
      final id = widget.initial?.id ??
          'tmp-${DateTime.now().millisecondsSinceEpoch}';
      final url = await ref
          .read(storageServiceProvider)
          .uploadCategoryImage(id, File(picked.path));
      setState(() => _imageUrl = url);
    } catch (e, s) {
      AppLogger.error(
        'admin.uploadCategoryImage',
        error: e,
        stack: s,
        context: {
          'categoryId': widget.initial?.id,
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
    if (_nameEn.text.trim().isEmpty || _nameFr.text.trim().isEmpty) return;
    setState(() => _busy = true);
    try {
      final c = ProductCategory(
        id: widget.initial?.id ?? '',
        nameEn: _nameEn.text.trim(),
        nameFr: _nameFr.text.trim(),
        imageUrl: _imageUrl,
        order: int.tryParse(_order.text) ?? 0,
        active: _active,
      );
      await ref.read(adminCatalogServiceProvider).upsertCategory(c);
      if (mounted) Navigator.pop(context);
    } catch (e, s) {
      AppLogger.error(
        'admin.upsertCategory',
        error: e,
        stack: s,
        context: {
          'id': widget.initial?.id,
          'nameEn': _nameEn.text.trim(),
        },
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
      padding:
          EdgeInsets.only(left: 20, right: 20, top: 20, bottom: bottom + 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.initial == null ? 'New category' : 'Edit category',
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 16),
          _ImagePicker(
            imageUrl: _imageUrl,
            uploading: _uploading,
            onPick: _pickImage,
            onRemove: () => setState(() => _imageUrl = null),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _nameEn,
            decoration: const InputDecoration(labelText: 'Name (English)'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _nameFr,
            decoration: const InputDecoration(labelText: 'Name (Français)'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _order,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Display order'),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Active'),
            value: _active,
            onChanged: (v) => setState(() => _active = v),
          ),
          const SizedBox(height: 8),
          ElevatedButton(
            onPressed: _busy ? null : _save,
            child: _busy
                ? const SizedBox(
                    height: 20,
                    width: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Text('Save'),
          ),
        ],
      ),
    );
  }
}

class _ImagePicker extends StatelessWidget {
  const _ImagePicker({
    required this.imageUrl,
    required this.uploading,
    required this.onPick,
    required this.onRemove,
  });

  final String? imageUrl;
  final bool uploading;
  final VoidCallback onPick;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Stack(
          children: [
            InkWell(
              onTap: uploading ? null : onPick,
              borderRadius: BorderRadius.circular(12),
              child: Container(
                width: 96,
                height: 96,
                decoration: BoxDecoration(
                  color: AppColors.cream,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.divider),
                ),
                clipBehavior: Clip.antiAlias,
                child: (imageUrl != null && imageUrl!.isNotEmpty)
                    ? CachedNetworkImage(
                        imageUrl: imageUrl!,
                        fit: BoxFit.cover,
                        errorWidget: (_, _, _) => const Icon(
                          Icons.broken_image_outlined,
                          color: AppColors.navy,
                        ),
                      )
                    : const Icon(
                        Icons.add_photo_alternate,
                        size: 36,
                        color: AppColors.navy,
                      ),
              ),
            ),
            if (uploading)
              Positioned.fill(
                child: Container(
                  color: Colors.black26,
                  child: const Center(
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(width: 16),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Category image',
                style: TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 2),
              const Text(
                'Shown on the Shop grid and as a banner on the category page.',
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  TextButton.icon(
                    onPressed: uploading ? null : onPick,
                    icon: const Icon(Icons.upload_outlined),
                    label: Text(
                      imageUrl == null ? 'Upload' : 'Replace',
                    ),
                  ),
                  if (imageUrl != null)
                    TextButton.icon(
                      onPressed: uploading ? null : onRemove,
                      icon: const Icon(Icons.delete_outline,
                          color: AppColors.error),
                      label: const Text(
                        'Remove',
                        style: TextStyle(color: AppColors.error),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}
