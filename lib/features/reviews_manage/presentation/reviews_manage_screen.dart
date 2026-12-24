import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/form_fields.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/reviews/presentation/report_review_dialog.dart';
import 'package:beauty/features/reviews_manage/data/reviews_manage_repository.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

class ReviewsManageScreen extends ConsumerStatefulWidget {
  const ReviewsManageScreen({required this.brandId, this.onBack, super.key});

  final String brandId;
  final VoidCallback? onBack;

  @override
  ConsumerState<ReviewsManageScreen> createState() =>
      _ReviewsManageScreenState();
}

class _ReviewsManageScreenState extends ConsumerState<ReviewsManageScreen> {
  final _uuid = const Uuid();
  AsyncViewStatus _status = AsyncViewStatus.loading;
  ReviewsManageOverview? _overview;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _status = AsyncViewStatus.loading);
    try {
      final data = await ref
          .read(reviewsManageRepositoryProvider)
          .fetchReviews(widget.brandId);
      if (!mounted) return;
      setState(() {
        _overview = data;
        _status = AsyncViewStatus.data;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _status = AsyncViewStatus.error);
    }
  }

  Future<void> _reply(ManagedServiceReviewItem item) async {
    final text = await showDialog<String>(
      context: context,
      builder: (_) => _ReplyDialog(initial: item.replyBody ?? ''),
    );
    if (text == null || text.trim().isEmpty || !mounted) return;
    await ref
        .read(reviewsManageRepositoryProvider)
        .replyToReview(reviewId: item.id, body: text, intentId: _uuid.v4());
    if (!mounted) return;
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = BeautyTokens.of(context);
    return Scaffold(
      appBar: AppTopBar(
        title: l10n.reviewsManageTitle,
        backLabel: widget.onBack == null ? null : l10n.designBack,
        onBack: widget.onBack,
      ),
      body: SafeArea(
        top: false,
        child: AsyncStateView<ReviewsManageOverview>(
          status: _status,
          data: _overview,
          onRetry: _load,
          dataBuilder: (context, overview) {
            if (overview.reviews.isEmpty) {
              return Center(
                child: EmptyState(message: l10n.exploreInsufficientRatings),
              );
            }
            return ListView(
              padding: const EdgeInsets.all(BeautySpacing.gutter),
              children: [
                for (final rev in overview.reviews) ...[
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              rev.authorName,
                              style: Theme.of(context).textTheme.titleSmall,
                            ),
                            Text('${rev.rating} / 5'),
                          ],
                        ),
                        if (rev.body != null) Text(rev.body!),
                        if (rev.replyBody != null) ...[
                          const SizedBox(height: BeautySpacing.space8),
                          DecoratedBox(
                            decoration: BoxDecoration(
                              color: colors.surfaceMuted,
                              borderRadius: BeautyRadii.sm,
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(
                                BeautySpacing.space8,
                              ),
                              child: Text(rev.replyBody!),
                            ),
                          ),
                        ],
                        const SizedBox(height: BeautySpacing.space8),
                        Wrap(
                          spacing: BeautySpacing.space8,
                          children: [
                            if (overview.canReply)
                              AppButton(
                                label: l10n.reviewsManageReplyCta,
                                size: AppButtonSize.sm,
                                variant: AppButtonVariant.outline,
                                onPressed: () => _reply(rev),
                              ),
                            AppButton(
                              label: l10n.lookDetailReportLabel,
                              size: AppButtonSize.sm,
                              variant: AppButtonVariant.ghost,
                              onPressed: () => showDialog<bool>(
                                context: context,
                                builder: (_) =>
                                    ReportReviewDialog(reviewId: rev.id),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: BeautySpacing.space12),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ReplyDialog extends StatefulWidget {
  const _ReplyDialog({required this.initial});

  final String initial;

  @override
  State<_ReplyDialog> createState() => _ReplyDialogState();
}

class _ReplyDialogState extends State<_ReplyDialog> {
  late final TextEditingController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = TextEditingController(text: widget.initial);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(l10n.reviewsManageReplyCta),
      content: AppTextField(
        label: l10n.reviewsManageReplyCta,
        controller: _ctrl,
        maxLines: 3,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.designCancel),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(_ctrl.text),
          child: Text(l10n.designSave),
        ),
      ],
    );
  }
}
