import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../core/logging/app_logger.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/models/review.dart';
import '../../../shared/services/auth_service.dart';
import '../../../shared/services/review_service.dart';

class ReviewsScreen extends ConsumerWidget {
  const ReviewsScreen({super.key, required this.productId});
  final String productId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(reviewsStreamProvider(productId));
    final user = ref.watch(appUserProvider).value;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(title: const Text('Reviews')),
      floatingActionButton: user == null
          ? null
          : FloatingActionButton.extended(
              backgroundColor: AppColors.navy,
              foregroundColor: Colors.white,
              onPressed: () => _openWriteSheet(context, ref, productId),
              icon: const Icon(Icons.rate_review_rounded),
              label: const Text('Write a review'),
            ),
      body: async.when(
        loading: () => const Center(
            child: CircularProgressIndicator(strokeWidth: 2)),
        error: (e, _) => Center(child: Text('$e')),
        data: (reviews) {
          if (reviews.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(Sp.xl),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.chat_bubble_outline_rounded,
                        size: 72, color: AppColors.divider),
                    const SizedBox(height: Sp.lg),
                    Text('No reviews yet', style: AppTextStyles.titleLg),
                    const SizedBox(height: Sp.sm),
                    Text(
                      'Be the first to share your experience!',
                      style: AppTextStyles.bodySecondary,
                    ),
                  ],
                ),
              ),
            );
          }

          // Rating summary
          final avg = reviews.fold<double>(0, (s, r) => s + r.rating) /
              reviews.length;

          return ListView.builder(
            padding: const EdgeInsets.fromLTRB(
                Sp.md, Sp.md, Sp.md, 80),
            itemCount: reviews.length + 1,
            itemBuilder: (_, i) {
              if (i == 0) {
                return _RatingSummary(
                    avg: avg, count: reviews.length);
              }
              return Padding(
                padding: const EdgeInsets.only(top: Sp.sm),
                child: _ReviewCard(r: reviews[i - 1]),
              );
            },
          );
        },
      ),
    );
  }

  Future<void> _openWriteSheet(
    BuildContext context,
    WidgetRef ref,
    String productId,
  ) async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius:
            BorderRadius.vertical(top: Radius.circular(Rd.xl)),
      ),
      builder: (_) => _WriteReviewSheet(productId: productId),
    );
  }
}

class _RatingSummary extends StatelessWidget {
  const _RatingSummary({required this.avg, required this.count});
  final double avg;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(Sp.md),
      margin: const EdgeInsets.only(bottom: Sp.md),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(Rd.md),
        boxShadow: AppShadows.card,
      ),
      child: Row(
        children: [
          Column(
            children: [
              Text(
                avg.toStringAsFixed(1),
                style: AppTextStyles.priceLg.copyWith(fontSize: 40),
              ),
              Row(
                children: List.generate(
                  5,
                  (i) => Icon(
                    i < avg.round()
                        ? Icons.star_rounded
                        : Icons.star_border_rounded,
                    color: AppColors.gold,
                    size: 16,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text('$count reviews', style: AppTextStyles.caption),
            ],
          ),
          const SizedBox(width: Sp.lg),
          const Expanded(child: SizedBox()),
        ],
      ),
    );
  }
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({required this.r});
  final Review r;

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
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: const BoxDecoration(
                  color: AppColors.cream,
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Text(
                    r.userName.isNotEmpty
                        ? r.userName.characters.first.toUpperCase()
                        : '?',
                    style: AppTextStyles.titleMd
                        .copyWith(color: AppColors.navy),
                  ),
                ),
              ),
              const SizedBox(width: Sp.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(r.userName, style: AppTextStyles.titleSm),
                    Text(
                      DateFormat('dd MMM yyyy').format(r.createdAt),
                      style: AppTextStyles.caption,
                    ),
                  ],
                ),
              ),
              Row(
                children: List.generate(
                  5,
                  (i) => Icon(
                    i < r.rating.round()
                        ? Icons.star_rounded
                        : Icons.star_border_rounded,
                    color: AppColors.gold,
                    size: 14,
                  ),
                ),
              ),
            ],
          ),
          if (r.comment.trim().isNotEmpty) ...[
            const SizedBox(height: Sp.sm),
            Text(r.comment, style: AppTextStyles.body),
          ],
        ],
      ),
    );
  }
}

class _WriteReviewSheet extends ConsumerStatefulWidget {
  const _WriteReviewSheet({required this.productId});
  final String productId;

  @override
  ConsumerState<_WriteReviewSheet> createState() => _WriteReviewSheetState();
}

class _WriteReviewSheetState extends ConsumerState<_WriteReviewSheet> {
  final _comment = TextEditingController();
  double _rating = 5;
  bool _busy = false;

  Future<void> _submit() async {
    setState(() => _busy = true);
    try {
      await ref.read(reviewServiceProvider).submit(
            productId: widget.productId,
            rating: _rating,
            comment: _comment.text.trim(),
          );
      if (mounted) Navigator.of(context).pop();
    } catch (e, s) {
      AppLogger.error(
        'review.submit',
        error: e,
        stack: s,
        context: {'productId': widget.productId, 'rating': _rating},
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

          Text('Rate this product', style: AppTextStyles.titleLg),
          const SizedBox(height: Sp.md),

          // Star picker
          Center(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(5, (i) {
                final v = i + 1;
                return GestureDetector(
                  onTap: () => setState(() => _rating = v.toDouble()),
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 4),
                    child: Icon(
                      v <= _rating
                          ? Icons.star_rounded
                          : Icons.star_border_rounded,
                      color: AppColors.gold,
                      size: 40,
                    ),
                  ),
                );
              }),
            ),
          ),

          const SizedBox(height: Sp.md),
          TextField(
            controller: _comment,
            minLines: 3,
            maxLines: 5,
            decoration: const InputDecoration(
              labelText: 'Your review (optional)',
              hintText: 'Share your experience…',
            ),
          ),
          const SizedBox(height: Sp.md),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              onPressed: _busy ? null : _submit,
              child: _busy
                  ? const SizedBox(
                      height: 20,
                      width: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    )
                  : const Text('Submit review'),
            ),
          ),
        ],
      ),
    );
  }
}
