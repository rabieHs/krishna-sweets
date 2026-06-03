import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/localization/locale_controller.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/models/product.dart';
import '../../../shared/services/catalog_service.dart';
import '../../../shared/widgets/product_card.dart';

class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  final _controller = TextEditingController();
  final _focusNode = FocusNode();
  Timer? _debounce;
  List<Product> _results = [];
  bool _busy = false;
  String _query = '';

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _onChanged(String q) {
    _debounce?.cancel();
    if (q.trim().isEmpty) {
      setState(() {
        _query = '';
        _results = [];
        _busy = false;
      });
      return;
    }
    setState(() => _busy = true);
    _debounce = Timer(const Duration(milliseconds: 350), () => _run(q));
  }

  Future<void> _run(String q) async {
    final results = await ref.read(catalogServiceProvider).search(q);
    if (!mounted) return;
    setState(() {
      _query = q;
      _results = results;
      _busy = false;
    });
  }

  void _clear() {
    _controller.clear();
    setState(() {
      _query = '';
      _results = [];
      _busy = false;
    });
    _focusNode.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final lang = ref.watch(localeProvider).languageCode;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: _SearchAppBar(
        controller: _controller,
        focusNode: _focusNode,
        lang: lang,
        onChanged: _onChanged,
        onClear: _query.isNotEmpty ? _clear : null,
      ),
      body: _body(lang),
    );
  }

  Widget _body(String lang) {
    if (_busy) {
      return const Center(
        child: CircularProgressIndicator(
          valueColor: AlwaysStoppedAnimation(AppColors.navy),
          strokeWidth: 2,
        ),
      );
    }

    if (_query.isEmpty) {
      return _EmptyPrompt(lang: lang);
    }

    if (_results.isEmpty) {
      return _NoResults(query: _query, lang: lang);
    }

    return _ResultsGrid(
      results: _results,
      query: _query,
      lang: lang,
    );
  }
}

// ─── AppBar with embedded search field ────────────────────────────────────
class _SearchAppBar extends StatelessWidget implements PreferredSizeWidget {
  const _SearchAppBar({
    required this.controller,
    required this.focusNode,
    required this.lang,
    required this.onChanged,
    this.onClear,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String lang;
  final ValueChanged<String> onChanged;
  final VoidCallback? onClear;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight + 16);

  @override
  Widget build(BuildContext context) {
    final hint = lang == 'fr' ? 'Rechercher un produit…' : 'Search sweets & snacks…';
    return Container(
      color: AppColors.gold,
      padding: EdgeInsets.fromLTRB(
        16,
        MediaQuery.of(context).padding.top + 12,
        16,
        12,
      ),
      child: Row(
        children: [
          // Back button
          GestureDetector(
            onTap: () => Navigator.of(context).pop(),
            child: const Icon(Icons.arrow_back_rounded,
                color: Colors.white, size: 24),
          ),
          const SizedBox(width: 12),

          // Search field
          Expanded(
            child: Container(
              height: 44,
              decoration: BoxDecoration(
                color: Colors.white.withAlpha(20),
                borderRadius: BorderRadius.circular(Rd.md),
                border: Border.all(color: Colors.white24),
              ),
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                children: [
                  const Icon(Icons.search_rounded,
                      color: Colors.white60, size: 20),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextField(
                      controller: controller,
                      focusNode: focusNode,
                      autofocus: true,
                      onChanged: onChanged,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                      ),
                      decoration: InputDecoration(
                        hintText: hint,
                        hintStyle: const TextStyle(
                          color: Colors.white54,
                          fontSize: 15,
                        ),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        isDense: true,
                        contentPadding: EdgeInsets.zero,
                        filled: false,
                      ),
                      cursorColor: AppColors.lime,
                    ),
                  ),
                  if (onClear != null)
                    GestureDetector(
                      onTap: onClear,
                      child: const Icon(Icons.close_rounded,
                          color: Colors.white70, size: 18),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// ─── Empty / prompt state ─────────────────────────────────────────────────
class _EmptyPrompt extends StatelessWidget {
  const _EmptyPrompt({required this.lang});
  final String lang;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(Sp.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                color: AppColors.cream,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.search_rounded,
                size: 40,
                color: AppColors.navy,
              ),
            ),
            const SizedBox(height: Sp.lg),
            Text(
              lang == 'fr'
                  ? 'Que cherchez-vous ?'
                  : 'What are you looking for?',
              style: AppTextStyles.titleLg,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: Sp.sm),
            Text(
              lang == 'fr'
                  ? 'Tapez le nom d\'un produit pour commencer'
                  : 'Type a product name to start',
              style: AppTextStyles.bodySecondary,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: Sp.xl),
            Wrap(
              spacing: Sp.sm,
              runSpacing: Sp.sm,
              alignment: WrapAlignment.center,
              children: [
                for (final tag in _suggestions(lang))
                  _SuggestionChip(label: tag),
              ],
            ),
          ],
        ),
      ),
    );
  }

  List<String> _suggestions(String lang) => lang == 'fr'
      ? ['Gulab Jamun', 'Barfi', 'Halwa', 'Jalebi', 'Samosa', 'Laddu']
      : ['Gulab Jamun', 'Barfi', 'Halwa', 'Jalebi', 'Samosa', 'Laddu'];
}

class _SuggestionChip extends StatelessWidget {
  const _SuggestionChip({required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(Rd.full),
        border: Border.all(color: AppColors.divider),
      ),
      child: Text(label, style: AppTextStyles.caption),
    );
  }
}

// ─── No results ───────────────────────────────────────────────────────────
class _NoResults extends StatelessWidget {
  const _NoResults({required this.query, required this.lang});
  final String query;
  final String lang;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(Sp.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.search_off_rounded,
                size: 72, color: AppColors.divider),
            const SizedBox(height: Sp.lg),
            Text(
              lang == 'fr'
                  ? 'Aucun résultat pour'
                  : 'No results for',
              style: AppTextStyles.bodySecondary,
            ),
            const SizedBox(height: 4),
            Text(
              '"$query"',
              style: AppTextStyles.titleMd,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: Sp.sm),
            Text(
              lang == 'fr'
                  ? 'Essayez un autre terme de recherche'
                  : 'Try a different search term',
              style: AppTextStyles.caption,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}

// ─── Results grid ─────────────────────────────────────────────────────────
class _ResultsGrid extends StatelessWidget {
  const _ResultsGrid({
    required this.results,
    required this.query,
    required this.lang,
  });

  final List<Product> results;
  final String query;
  final String lang;

  @override
  Widget build(BuildContext context) {
    final count = results.length;
    final label = lang == 'fr'
        ? '$count résultat${count > 1 ? 's' : ''} pour "$query"'
        : '$count result${count > 1 ? 's' : ''} for "$query"';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(Sp.md, Sp.md, Sp.md, Sp.sm),
          child: Text(label, style: AppTextStyles.caption),
        ),
        Expanded(
          child: GridView.builder(
            padding: const EdgeInsets.fromLTRB(Sp.md, 0, Sp.md, Sp.md),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 0.58,
            ),
            itemCount: results.length,
            itemBuilder: (_, i) => ProductCard(product: results[i]),
          ),
        ),
      ],
    );
  }
}
