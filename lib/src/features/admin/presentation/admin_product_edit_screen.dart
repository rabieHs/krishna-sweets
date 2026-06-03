import 'dart:io';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/logging/app_logger.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/models/product.dart';
import '../../../shared/services/admin_catalog_service.dart';
import '../../../shared/services/catalog_service.dart';
import '../../../shared/services/storage_service.dart';
import 'admin_guard.dart';

class AdminProductEditScreen extends ConsumerStatefulWidget {
  const AdminProductEditScreen({super.key, this.initial});
  final Product? initial;

  @override
  ConsumerState<AdminProductEditScreen> createState() => _State();
}

class _State extends ConsumerState<AdminProductEditScreen> {
  final _form = GlobalKey<FormState>();
  late final _nameEn =
      TextEditingController(text: widget.initial?.nameEn ?? '');
  late final _nameFr =
      TextEditingController(text: widget.initial?.nameFr ?? '');
  late final _descEn =
      TextEditingController(text: widget.initial?.descEn ?? '');
  late final _descFr =
      TextEditingController(text: widget.initial?.descFr ?? '');
  late final _price = TextEditingController(
    text: widget.initial?.price.toStringAsFixed(2) ?? '',
  );
  late final _stock = TextEditingController(
    text: widget.initial?.stock.toString() ?? '0',
  );

  late String? _categoryId = widget.initial?.categoryId;
  late bool _bestseller = widget.initial?.isBestseller ?? false;
  late bool _newArrival = widget.initial?.isNewArrival ?? false;
  late bool _festive = widget.initial?.isFestive ?? false;
  late List<String> _images =
      List<String>.from(widget.initial?.images ?? const []);

  late SellBy _sellBy = widget.initial?.sellBy ?? SellBy.piece;
  // Per-tier price text controllers, seeded from existing weightPrices.
  late final Map<WeightTier, TextEditingController> _weightCtrls = {
    for (final t in WeightTier.values)
      t: TextEditingController(
        text: (widget.initial?.weightPrices[t] ?? 0) > 0
            ? widget.initial!.weightPrices[t]!.toStringAsFixed(2)
            : '',
      ),
  };

  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    for (final c in _weightCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _isEdit => widget.initial != null;

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 85,
      maxWidth: 1600,
    );
    if (picked == null) return;

    setState(() => _busy = true);
    try {
      final productId = widget.initial?.id ?? 'tmp-${DateTime.now().millisecondsSinceEpoch}';
      final url = await ref
          .read(storageServiceProvider)
          .uploadProductImage(productId, File(picked.path));
      setState(() => _images = [..._images, url]);
    } catch (e, s) {
      AppLogger.error(
        'admin.uploadProductImage',
        error: e,
        stack: s,
        context: {
          'productId': widget.initial?.id,
          'localPath': picked.path,
        },
      );
      setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    if (!_form.currentState!.validate()) return;
    if (_categoryId == null || _categoryId!.isEmpty) {
      setState(() => _error = 'Please choose a category');
      return;
    }

    // Collect per-tier weight prices when sold by weight.
    final weightPrices = <WeightTier, double>{};
    if (_sellBy == SellBy.weight) {
      for (final t in WeightTier.values) {
        final raw = _weightCtrls[t]!.text.trim().replaceAll(',', '.');
        final v = double.tryParse(raw);
        if (v != null && v > 0) weightPrices[t] = v;
      }
      if (weightPrices.isEmpty) {
        setState(() =>
            _error = 'Set at least one weight price (250g, 500g, 1kg or 2kg)');
        return;
      }
    }

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      // For weight-sold products keep `price` as the lowest tier — it's
      // shown as a fallback on legacy listings + used as the cart fallback.
      final fallbackPrice = _sellBy == SellBy.weight
          ? weightPrices.values.reduce((a, b) => a < b ? a : b)
          : (double.tryParse(_price.text.replaceAll(',', '.')) ?? 0);

      final product = Product(
        id: widget.initial?.id ?? '',
        nameEn: _nameEn.text.trim(),
        nameFr: _nameFr.text.trim(),
        descEn: _descEn.text.trim(),
        descFr: _descFr.text.trim(),
        price: fallbackPrice,
        images: _images,
        categoryId: _categoryId!,
        stock: int.tryParse(_stock.text) ?? 0,
        isBestseller: _bestseller,
        isNewArrival: _newArrival,
        isFestive: _festive,
        rating: widget.initial?.rating ?? 0,
        reviewCount: widget.initial?.reviewCount ?? 0,
        createdAt: widget.initial?.createdAt ?? DateTime.now(),
        sellBy: _sellBy,
        weightPrices: weightPrices,
      );
      if (_isEdit) {
        await ref
            .read(adminCatalogServiceProvider)
            .updateProduct(product);
      } else {
        await ref
            .read(adminCatalogServiceProvider)
            .createProduct(product);
      }
      if (mounted) context.pop();
    } catch (e, s) {
      AppLogger.error(
        _isEdit ? 'admin.updateProduct' : 'admin.createProduct',
        error: e,
        stack: s,
        context: {
          'productId': widget.initial?.id,
          'categoryId': _categoryId,
          'nameEn': _nameEn.text.trim(),
        },
      );
      setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final categories = ref.watch(categoriesStreamProvider);

    return AdminGuard(
      child: Scaffold(
        appBar: AppBar(
          title: Text(_isEdit ? 'Edit product' : 'New product'),
        ),
        body: Form(
          key: _form,
          child: ListView(
            padding: const EdgeInsets.all(20),
            children: [
              _Section(
                title: 'Images',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      height: 100,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: _images.length + 1,
                        separatorBuilder: (_, _) =>
                            const SizedBox(width: 8),
                        itemBuilder: (_, i) {
                          if (i == _images.length) {
                            return InkWell(
                              onTap: _pickImage,
                              child: Container(
                                width: 100,
                                decoration: BoxDecoration(
                                  color: AppColors.cream,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                    color: AppColors.divider,
                                  ),
                                ),
                                child: const Icon(Icons.add_photo_alternate,
                                    size: 32, color: AppColors.navy),
                              ),
                            );
                          }
                          return Stack(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: SizedBox(
                                  width: 100,
                                  height: 100,
                                  child: CachedNetworkImage(
                                    imageUrl: _images[i],
                                    fit: BoxFit.cover,
                                  ),
                                ),
                              ),
                              Positioned(
                                top: 2,
                                right: 2,
                                child: InkWell(
                                  onTap: () => setState(
                                    () =>
                                        _images = [..._images]..removeAt(i),
                                  ),
                                  child: Container(
                                    padding: const EdgeInsets.all(2),
                                    decoration: const BoxDecoration(
                                      color: Colors.white,
                                      shape: BoxShape.circle,
                                    ),
                                    child: const Icon(Icons.close, size: 16),
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
              _Section(
                title: 'Name',
                child: Column(
                  children: [
                    _textField(_nameEn, 'Name (English)'),
                    const SizedBox(height: 8),
                    _textField(_nameFr, 'Name (Français)'),
                  ],
                ),
              ),
              _Section(
                title: 'Description',
                child: Column(
                  children: [
                    _textField(_descEn, 'Description (EN)', multiline: true),
                    const SizedBox(height: 8),
                    _textField(_descFr, 'Description (FR)', multiline: true),
                  ],
                ),
              ),
              _Section(
                title: 'How is it sold?',
                child: SegmentedButton<SellBy>(
                  segments: const [
                    ButtonSegment(
                      value: SellBy.piece,
                      label: Text('By piece'),
                      icon: Icon(Icons.cookie_outlined),
                    ),
                    ButtonSegment(
                      value: SellBy.weight,
                      label: Text('By weight'),
                      icon: Icon(Icons.scale_outlined),
                    ),
                  ],
                  selected: {_sellBy},
                  onSelectionChanged: (s) =>
                      setState(() => _sellBy = s.first),
                ),
              ),
              if (_sellBy == SellBy.piece)
                _Section(
                  title: 'Pricing & stock',
                  child: Row(
                    children: [
                      Expanded(
                        child: _textField(
                          _price,
                          'Price (€)',
                          keyboard: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: _textField(
                          _stock,
                          'Stock',
                          keyboard: TextInputType.number,
                        ),
                      ),
                    ],
                  ),
                )
              else
                _Section(
                  title: 'Weight prices (€)',
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Leave blank to skip a weight. At least one is required.',
                        style: TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _weightPriceField(WeightTier.g250),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _weightPriceField(WeightTier.g500),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: _weightPriceField(WeightTier.kg1),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: _weightPriceField(WeightTier.kg2),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      _textField(
                        _stock,
                        'Stock',
                        keyboard: TextInputType.number,
                      ),
                    ],
                  ),
                ),
              _Section(
                title: 'Category',
                child: categories.when(
                  loading: () =>
                      const LinearProgressIndicator(minHeight: 2),
                  error: (e, _) => Text('$e'),
                  data: (cats) => DropdownButtonFormField<String>(
                    initialValue: _categoryId,
                    items: [
                      for (final c in cats)
                        DropdownMenuItem(
                          value: c.id,
                          child: Text(c.nameEn),
                        ),
                    ],
                    onChanged: (v) => setState(() => _categoryId = v),
                    decoration:
                        const InputDecoration(labelText: 'Category'),
                  ),
                ),
              ),
              _Section(
                title: 'Flags',
                child: Column(
                  children: [
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Bestseller'),
                      value: _bestseller,
                      onChanged: (v) =>
                          setState(() => _bestseller = v),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('New arrival'),
                      value: _newArrival,
                      onChanged: (v) =>
                          setState(() => _newArrival = v),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Festive special'),
                      value: _festive,
                      onChanged: (v) => setState(() => _festive = v),
                    ),
                  ],
                ),
              ),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    _error!,
                    style: const TextStyle(color: AppColors.error),
                  ),
                ),
              const SizedBox(height: 16),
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
                    : Text(_isEdit ? 'Save' : 'Create'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _textField(
    TextEditingController c,
    String label, {
    bool multiline = false,
    TextInputType? keyboard,
  }) {
    return TextFormField(
      controller: c,
      minLines: multiline ? 3 : 1,
      maxLines: multiline ? 6 : 1,
      keyboardType: keyboard,
      decoration: InputDecoration(labelText: label),
      validator: (v) =>
          (v == null || v.trim().isEmpty) ? 'Required' : null,
    );
  }

  Widget _weightPriceField(WeightTier tier) {
    return TextFormField(
      controller: _weightCtrls[tier],
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(
        labelText: tier.label,
        prefixText: '€ ',
      ),
      validator: (v) {
        final s = (v ?? '').trim();
        if (s.isEmpty) return null; // optional tier
        final n = double.tryParse(s.replaceAll(',', '.'));
        if (n == null || n <= 0) return 'Invalid';
        return null;
      },
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.child});
  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 8),
          child,
        ],
      ),
    );
  }
}

