import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/app_toast.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/collab_business/castings/data/castings_repository.dart';
import 'package:beauty/features/collab_business/castings/domain/casting_models.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

class BusinessCastingsScreen extends ConsumerStatefulWidget {
  const BusinessCastingsScreen({
    required this.brandId,
    this.onCreateCasting,
    this.onEditCasting,
    this.onOpenApplications,
    this.onBack,
    super.key,
  });

  final String brandId;
  final VoidCallback? onCreateCasting;
  final ValueChanged<BrandCastingItem>? onEditCasting;
  final ValueChanged<String>? onOpenApplications;
  final VoidCallback? onBack;

  @override
  ConsumerState<BusinessCastingsScreen> createState() =>
      _BusinessCastingsScreenState();
}

class _BusinessCastingsScreenState
    extends ConsumerState<BusinessCastingsScreen> {
  final _uuid = const Uuid();
  AsyncViewStatus _status = AsyncViewStatus.loading;
  List<BrandCastingItem> _items = const [];
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _status = AsyncViewStatus.loading);
    try {
      final list = await ref
          .read(castingsRepositoryProvider)
          .fetchBrandCastings(widget.brandId);
      if (!mounted) return;
      setState(() {
        _items = list;
        _status = AsyncViewStatus.data;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _status = AsyncViewStatus.error);
    }
  }

  Future<void> _submitForReview(BrandCastingItem item) async {
    if (_busy) return;
    setState(() => _busy = true);
    final res = await ref
        .read(castingsRepositoryProvider)
        .submitForReview(
          castingId: item.id,
          expectedVersion: item.version,
          intentId: _uuid.v4(),
        );
    if (!mounted) return;
    setState(() => _busy = false);
    final l10n = AppLocalizations.of(context)!;
    if (res.isSuccess) {
      AppToast.show(
        context,
        l10n.castingsPublishedToast,
        tone: AppToastTone.success,
      );
      await _load();
    } else {
      final msg = res.error!.code == 'QUOTA_EXCEEDED'
          ? l10n.castingsQuotaExceeded
          : res.error!.messageKey;
      AppToast.show(context, msg, tone: AppToastTone.danger);
    }
  }

  Future<void> _close(BrandCastingItem item) async {
    if (_busy) return;
    setState(() => _busy = true);
    final res = await ref
        .read(castingsRepositoryProvider)
        .closeCasting(
          castingId: item.id,
          expectedVersion: item.version,
          intentId: _uuid.v4(),
        );
    if (!mounted) return;
    setState(() => _busy = false);
    final l10n = AppLocalizations.of(context)!;
    if (res.isSuccess) {
      AppToast.show(
        context,
        l10n.castingsClosedToast,
        tone: AppToastTone.success,
      );
      await _load();
    } else {
      AppToast.show(context, res.error!.messageKey, tone: AppToastTone.danger);
    }
  }

  Future<void> _cancel(BrandCastingItem item) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        title: Text(l10n.castingsCancelConfirmTitle),
        content: Text(l10n.castingsCancelConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogCtx).pop(false),
            child: Text(l10n.designCancel),
          ),
          AppButton(
            label: l10n.castingsCancelCta,
            variant: AppButtonVariant.destructive,
            onPressed: () => Navigator.of(dialogCtx).pop(true),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted || _busy) return;
    setState(() => _busy = true);
    final res = await ref
        .read(castingsRepositoryProvider)
        .cancelCasting(
          castingId: item.id,
          expectedVersion: item.version,
          intentId: _uuid.v4(),
        );
    if (!mounted) return;
    setState(() => _busy = false);
    if (res.isSuccess) {
      AppToast.show(
        context,
        l10n.castingsCancelledToast,
        tone: AppToastTone.success,
      );
      await _load();
    } else {
      AppToast.show(context, res.error!.messageKey, tone: AppToastTone.danger);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = BeautyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppTopBar(title: l10n.castingsTitle, onBack: widget.onBack),
      body: SafeArea(
        top: false,
        child: AsyncStateView<List<BrandCastingItem>>(
          status: _status,
          data: _items,
          onRetry: _load,
          dataBuilder: (context, items) => RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              padding: const EdgeInsets.all(BeautySpacing.gutter),
              children: [
                if (widget.onCreateCasting != null) ...[
                  AppButton(
                    label: l10n.castingsCreateCta,
                    onPressed: widget.onCreateCasting,
                  ),
                  const SizedBox(height: BeautySpacing.space16),
                ],
                if (items.isEmpty)
                  EmptyState(message: l10n.castingsEmpty)
                else
                  for (final item in items) ...[
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  item.title,
                                  style: textTheme.titleMedium,
                                ),
                              ),
                              if (item.isFilled)
                                DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: colors.warningContainer,
                                    borderRadius: BeautyRadii.pill,
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: BeautySpacing.space8,
                                      vertical: BeautySpacing.space4,
                                    ),
                                    child: Text(
                                      l10n.castingsFilledBadge,
                                      style: textTheme.labelSmall?.copyWith(
                                        color: colors.warning,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: BeautySpacing.space4),
                          Wrap(
                            spacing: BeautySpacing.space8,
                            runSpacing: BeautySpacing.space4,
                            children: [
                              _StatusChip(label: item.castingStatus),
                              if (item.reviewState != 'NOT_REQUIRED')
                                _StatusChip(label: item.reviewState),
                              _StatusChip(
                                label:
                                    '${item.occupiedSeats}/${item.modelSlots}',
                              ),
                            ],
                          ),
                          if (item.isPendingReview) ...[
                            const SizedBox(height: BeautySpacing.space8),
                            DecoratedBox(
                              decoration: BoxDecoration(
                                color: colors.warningContainer,
                                borderRadius: BeautyRadii.sm,
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(
                                  BeautySpacing.space8,
                                ),
                                child: Text(
                                  l10n.castingsPendingReviewNote,
                                  style: textTheme.bodySmall?.copyWith(
                                    color: colors.warning,
                                  ),
                                ),
                              ),
                            ),
                          ] else if (item.isChangesRequested) ...[
                            const SizedBox(height: BeautySpacing.space8),
                            DecoratedBox(
                              decoration: BoxDecoration(
                                color: colors.warningContainer,
                                borderRadius: BeautyRadii.sm,
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(
                                  BeautySpacing.space8,
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      l10n.castingsChangesRequestedTitle,
                                      style: textTheme.labelMedium?.copyWith(
                                        color: colors.warning,
                                      ),
                                    ),
                                    if (item.reviewerNote != null &&
                                        item.reviewerNote!.trim().isNotEmpty)
                                      Text(
                                        item.reviewerNote!,
                                        style: textTheme.bodySmall,
                                      ),
                                  ],
                                ),
                              ),
                            ),
                          ] else if (item.isRejected) ...[
                            const SizedBox(height: BeautySpacing.space8),
                            Text(
                              l10n.castingsRejectedTitle,
                              style: textTheme.bodySmall?.copyWith(
                                color: colors.danger,
                              ),
                            ),
                          ],
                          const SizedBox(height: BeautySpacing.space12),
                          Wrap(
                            spacing: BeautySpacing.space8,
                            runSpacing: BeautySpacing.space8,
                            children: [
                              if (widget.onOpenApplications != null)
                                AppButton(
                                  label: l10n.castingsViewAppsCta,
                                  variant: AppButtonVariant.outline,
                                  onPressed: () =>
                                      widget.onOpenApplications!(item.id),
                                ),
                              if (item.canEdit && widget.onEditCasting != null)
                                AppButton(
                                  label: l10n.portfolioEditCta,
                                  variant: AppButtonVariant.outline,
                                  onPressed: () => widget.onEditCasting!(item),
                                ),
                              if (item.isChangesRequested ||
                                  item.castingStatus == 'DRAFT')
                                AppButton(
                                  label: l10n.castingsSubmitReviewCta,
                                  variant: AppButtonVariant.outline,
                                  onPressed: _busy
                                      ? null
                                      : () => _submitForReview(item),
                                ),
                              if (item.canClose)
                                AppButton(
                                  label: l10n.castingsCloseCta,
                                  variant: AppButtonVariant.outline,
                                  onPressed: _busy ? null : () => _close(item),
                                ),
                              if (item.canCancel)
                                AppButton(
                                  label: l10n.castingsCancelCta,
                                  variant: AppButtonVariant.destructive,
                                  onPressed: _busy ? null : () => _cancel(item),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: BeautySpacing.space12),
                  ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = BeautyTokens.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceMuted,
        borderRadius: BeautyRadii.pill,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: BeautySpacing.space8,
          vertical: BeautySpacing.space4,
        ),
        child: Text(label, style: Theme.of(context).textTheme.labelSmall),
      ),
    );
  }
}
