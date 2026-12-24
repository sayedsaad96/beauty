import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/app_toast.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/collab_shared/agreement/data/agreement_repository.dart';
import 'package:beauty/features/collab_shared/agreement/domain/agreement_models.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

class AgreementDetailView extends ConsumerStatefulWidget {
  const AgreementDetailView({
    required this.agreementId,
    required this.isBrandView,
    this.isolationBannerText,
    this.onStartVerification,
    this.onRebook,
    this.onReportSafety,
    super.key,
  });

  final String agreementId;
  final bool isBrandView;
  final String? isolationBannerText;
  final VoidCallback? onStartVerification;
  final VoidCallback? onRebook;
  final VoidCallback? onReportSafety;

  @override
  ConsumerState<AgreementDetailView> createState() =>
      _AgreementDetailViewState();
}

class _AgreementDetailViewState extends ConsumerState<AgreementDetailView> {
  final _uuid = const Uuid();
  AsyncViewStatus _status = AsyncViewStatus.loading;
  AgreementDetailData? _data;
  bool _busy = false;
  String? _revealedPhone;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _status = AsyncViewStatus.loading);
    try {
      final data = await ref
          .read(agreementRepositoryProvider)
          .fetchAgreementDetail(
            agreementId: widget.agreementId,
            isBrandView: widget.isBrandView,
          );
      if (!mounted) return;
      setState(() {
        _data = data;
        _status = AsyncViewStatus.data;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _status = AsyncViewStatus.error);
    }
  }

  String _mapError(AppLocalizations l10n, String code, String key) {
    if (code == 'CASTING_FULL') return l10n.agreementConfirmCastingFull;
    if (code == 'SLOT_UNAVAILABLE') {
      return l10n.agreementConfirmSlotUnavailable;
    }
    if (code == 'ELIGIBILITY_PENDING') {
      return l10n.agreementEligibilityPending;
    }
    if (code == 'CONFIRMATION_BLOCKED') return l10n.agreementConfirmBlocked;
    return key;
  }

  Future<void> _runAction(
    Future<dynamic> Function(AgreementRepository repo) call,
  ) async {
    if (_busy) return;
    setState(() => _busy = true);
    final res = await call(ref.read(agreementRepositoryProvider));
    if (!mounted) return;
    setState(() => _busy = false);
    final l10n = AppLocalizations.of(context)!;
    if (res.isSuccess == true) {
      AppToast.show(
        context,
        l10n.agreementActionDoneToast,
        tone: AppToastTone.success,
      );
      await _load();
    } else {
      final err = res.error;
      AppToast.show(
        context,
        _mapError(l10n, err.code as String, err.messageKey as String),
        tone: AppToastTone.danger,
      );
    }
  }

  Future<void> _revealContact(AgreementDetailData data) async {
    final res = await ref
        .read(agreementRepositoryProvider)
        .revealContact(
          agreementId: data.id,
          expectedVersion: data.version,
          intentId: _uuid.v4(),
        );
    if (!mounted) return;
    if (res.isSuccess) {
      setState(() => _revealedPhone = res.value);
    } else {
      AppToast.show(context, res.error!.messageKey, tone: AppToastTone.danger);
    }
  }

  Future<void> _promptTextAndRun({
    required String title,
    required Future<void> Function(String text) onSubmit,
  }) async {
    final text = await showDialog<String>(
      context: context,
      builder: (_) => _ReasonInputDialog(title: title),
    );
    if (text == null || text.trim().isEmpty || !mounted) return;
    await onSubmit(text.trim());
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = BeautyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;

    return AsyncStateView<AgreementDetailData>(
      status: _status,
      data: _data,
      onRetry: _load,
      dataBuilder: (context, data) {
        final activeTerms = data.activeVersion?.terms;
        final diffs = computeTermsDiff(
          data.previousVersion?.terms,
          activeTerms,
        );
        return RefreshIndicator(
          onRefresh: _load,
          child: ListView(
            padding: const EdgeInsets.all(BeautySpacing.gutter),
            children: [
              if (widget.isolationBannerText != null) ...[
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.plumDeep,
                    borderRadius: BeautyRadii.md,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(BeautySpacing.space12),
                    child: Text(
                      widget.isolationBannerText!,
                      style: textTheme.bodySmall?.copyWith(
                        color: colors.champagne,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: BeautySpacing.space12),
              ],
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            l10n.agreementDetailTitle,
                            style: textTheme.titleLarge,
                          ),
                        ),
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: colors.surfaceMuted,
                            borderRadius: BeautyRadii.pill,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: BeautySpacing.space8,
                              vertical: BeautySpacing.space4,
                            ),
                            child: Text(
                              data.status,
                              style: textTheme.labelSmall,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (data.status == 'AWAITING_VERIFICATION') ...[
                      const SizedBox(height: BeautySpacing.space8),
                      Text(
                        l10n.agreementEligibilityPending,
                        style: textTheme.bodySmall?.copyWith(
                          color: colors.warning,
                        ),
                      ),
                      if (widget.onStartVerification != null) ...[
                        const SizedBox(height: BeautySpacing.space8),
                        AppButton(
                          label: l10n.agreementConfirmCta,
                          onPressed: widget.onStartVerification,
                        ),
                      ],
                    ],
                    const SizedBox(height: BeautySpacing.space12),
                    if (data.canConfirm)
                      AppButton(
                        label: l10n.agreementConfirmCta,
                        loading: _busy,
                        onPressed: () => _runAction(
                          (repo) => repo.confirmAgreement(
                            agreementId: data.id,
                            expectedVersion: data.version,
                            agreementVersionId: data.activeVersionId!,
                            intentId: _uuid.v4(),
                          ),
                        ),
                      )
                    else if (data.status == 'READY_TO_CONFIRM' && !data.canSign)
                      Text(
                        l10n.agreementSignerRequiredNote,
                        style: textTheme.bodySmall?.copyWith(
                          color: colors.warning,
                        ),
                      ),
                    if (data.status == 'AWAITING_APPROVALS' &&
                        data.activeVersionId != null &&
                        data.canSign) ...[
                      const SizedBox(height: BeautySpacing.space8),
                      AppButton(
                        label: l10n.agreementApproveCta,
                        variant: AppButtonVariant.outline,
                        loading: _busy,
                        onPressed: () => _runAction(
                          (repo) => repo.approveTerms(
                            agreementId: data.id,
                            expectedVersion: data.version,
                            agreementVersionId: data.activeVersionId!,
                            intentId: _uuid.v4(),
                          ),
                        ),
                      ),
                    ],
                    if (data.status != 'CANCELLED' &&
                        data.status != 'DISPUTED' &&
                        data.canSign) ...[
                      const SizedBox(height: BeautySpacing.space8),
                      AppButton(
                        label: l10n.agreementCancelCta,
                        variant: AppButtonVariant.destructive,
                        onPressed: _busy
                            ? null
                            : () => _promptTextAndRun(
                                title: l10n.agreementCancelCta,
                                onSubmit: (reason) => _runAction(
                                  (repo) => repo.cancelAgreement(
                                    agreementId: data.id,
                                    expectedVersion: data.version,
                                    reasonCode: 'PARTY_CANCELLED',
                                    reasonText: reason,
                                    intentId: _uuid.v4(),
                                  ),
                                ),
                              ),
                      ),
                    ],
                    if (widget.onRebook != null &&
                        (data.status == 'CONFIRMED' ||
                            data.status == 'CANCELLED')) ...[
                      const SizedBox(height: BeautySpacing.space8),
                      AppButton(
                        label: l10n.agreementRebookCta,
                        variant: AppButtonVariant.outline,
                        onPressed: widget.onRebook,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: BeautySpacing.space12),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.agreementVersionTimelineTitle,
                      style: textTheme.titleSmall,
                    ),
                    for (final v in data.versions)
                      Padding(
                        padding: const EdgeInsets.only(
                          top: BeautySpacing.space4,
                        ),
                        child: Text(
                          l10n.termsVersionBadge(v.versionNo),
                          style: textTheme.bodySmall,
                        ),
                      ),
                    if (diffs.isNotEmpty) ...[
                      const SizedBox(height: BeautySpacing.space8),
                      Text(
                        l10n.agreementDiffTitle,
                        style: textTheme.labelMedium,
                      ),
                      for (final d in diffs)
                        Text('• $d', style: textTheme.bodySmall),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: BeautySpacing.space12),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l10n.agreementPaymentManualNotice,
                      style: textTheme.labelMedium?.copyWith(
                        color: colors.warning,
                      ),
                    ),
                    const SizedBox(height: BeautySpacing.space8),
                    if (!data.canViewFinance)
                      Text(
                        l10n.agreementPaymentHiddenNote,
                        style: textTheme.bodySmall,
                      )
                    else ...[
                      if (data.paymentStatus != null)
                        Text(data.paymentStatus!, style: textTheme.titleSmall),
                      if (activeTerms?.amount != null)
                        Text(
                          '${activeTerms!.amount!.toStringAsFixed(0)} ${activeTerms.currency ?? 'EGP'}',
                          style: textTheme.bodyMedium,
                        ),
                      const SizedBox(height: BeautySpacing.space8),
                      Wrap(
                        spacing: BeautySpacing.space8,
                        runSpacing: BeautySpacing.space8,
                        children: [
                          AppButton(
                            label: l10n.agreementPaymentMarkSent,
                            variant: AppButtonVariant.outline,
                            size: AppButtonSize.sm,
                            onPressed: _busy
                                ? null
                                : () => _runAction(
                                    (repo) => repo.paymentEvent(
                                      agreementId: data.id,
                                      expectedVersion: data.paymentVersion,
                                      event: 'MARKED_SENT',
                                      intentId: _uuid.v4(),
                                    ),
                                  ),
                          ),
                          AppButton(
                            label: l10n.agreementPaymentConfirmReceived,
                            size: AppButtonSize.sm,
                            onPressed: _busy
                                ? null
                                : () => _runAction(
                                    (repo) => repo.paymentEvent(
                                      agreementId: data.id,
                                      expectedVersion: data.paymentVersion,
                                      event: 'RECEIVED_CONFIRMED',
                                      intentId: _uuid.v4(),
                                    ),
                                  ),
                          ),
                          AppButton(
                            label: l10n.agreementPaymentDispute,
                            variant: AppButtonVariant.destructive,
                            size: AppButtonSize.sm,
                            onPressed: _busy
                                ? null
                                : () => _promptTextAndRun(
                                    title: l10n.agreementPaymentDispute,
                                    onSubmit: (reason) => _runAction(
                                      (repo) => repo.paymentEvent(
                                        agreementId: data.id,
                                        expectedVersion: data.paymentVersion,
                                        event: 'DISPUTED',
                                        reasonText: reason,
                                        intentId: _uuid.v4(),
                                      ),
                                    ),
                                  ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: BeautySpacing.space12),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l10n.agreementDeliverablesTitle,
                      style: textTheme.titleSmall,
                    ),
                    for (final d in data.deliverables) ...[
                      const SizedBox(height: BeautySpacing.space8),
                      Text(
                        '${d.type} (${d.quantity}) · ${d.status}',
                        style: textTheme.bodySmall,
                      ),
                      Wrap(
                        spacing: BeautySpacing.space8,
                        children: [
                          AppButton(
                            label: l10n.agreementSubmitLinkCta,
                            variant: AppButtonVariant.outline,
                            size: AppButtonSize.sm,
                            onPressed: _busy
                                ? null
                                : () => _promptTextAndRun(
                                    title: l10n.agreementSubmitLinkCta,
                                    onSubmit: (url) => _runAction(
                                      (repo) => repo.submitDeliverable(
                                        agreementId: data.id,
                                        expectedVersion: d.version,
                                        deliverableId: d.id,
                                        url: url,
                                        intentId: _uuid.v4(),
                                      ),
                                    ),
                                  ),
                          ),
                          AppButton(
                            label: l10n.agreementReceiveDeliverableCta,
                            size: AppButtonSize.sm,
                            onPressed: _busy
                                ? null
                                : () => _runAction(
                                    (repo) => repo.acknowledgeDeliverable(
                                      agreementId: data.id,
                                      expectedVersion: d.version,
                                      deliverableId: d.id,
                                      decision: 'RECEIVED',
                                      intentId: _uuid.v4(),
                                    ),
                                  ),
                          ),
                          AppButton(
                            label: l10n.agreementRevisionCta,
                            variant: AppButtonVariant.outline,
                            size: AppButtonSize.sm,
                            onPressed: _busy
                                ? null
                                : () => _promptTextAndRun(
                                    title: l10n.agreementRevisionCta,
                                    onSubmit: (note) => _runAction(
                                      (repo) => repo.acknowledgeDeliverable(
                                        agreementId: data.id,
                                        expectedVersion: d.version,
                                        deliverableId: d.id,
                                        decision: 'REVISION_REQUESTED',
                                        revisionNote: note,
                                        intentId: _uuid.v4(),
                                      ),
                                    ),
                                  ),
                          ),
                          AppButton(
                            label: l10n.agreementWaiveCta,
                            variant: AppButtonVariant.outline,
                            size: AppButtonSize.sm,
                            onPressed: _busy
                                ? null
                                : () => _runAction(
                                    (repo) => repo.acknowledgeDeliverable(
                                      agreementId: data.id,
                                      expectedVersion: d.version,
                                      deliverableId: d.id,
                                      decision: 'WAIVED',
                                      intentId: _uuid.v4(),
                                    ),
                                  ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: BeautySpacing.space12),
              if (data.canViewContact)
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        l10n.agreementPhoneShareTitle,
                        style: textTheme.titleSmall,
                      ),
                      const SizedBox(height: BeautySpacing.space8),
                      if (_revealedPhone != null)
                        Text(_revealedPhone!, style: textTheme.bodyMedium),
                      Wrap(
                        spacing: BeautySpacing.space8,
                        children: [
                          AppButton(
                            label: data.ownPhoneShared
                                ? l10n.agreementPhoneRevokeCta
                                : l10n.agreementPhoneGrantCta,
                            variant: AppButtonVariant.outline,
                            size: AppButtonSize.sm,
                            onPressed: _busy
                                ? null
                                : () => _runAction(
                                    (repo) => repo.setPhoneShare(
                                      agreementId: data.id,
                                      expectedVersion: data.version,
                                      grant: !data.ownPhoneShared,
                                      intentId: _uuid.v4(),
                                    ),
                                  ),
                          ),
                          AppButton(
                            label: l10n.agreementPhoneRevealCta,
                            size: AppButtonSize.sm,
                            onPressed: _busy
                                ? null
                                : () => _revealContact(data),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: BeautySpacing.space12),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l10n.agreementDisputesTitle,
                      style: textTheme.titleSmall,
                    ),
                    for (final d in data.disputes)
                      Text(
                        '${d.reasonCode} · ${d.status}',
                        style: textTheme.bodySmall,
                      ),
                    const SizedBox(height: BeautySpacing.space8),
                    AppButton(
                      label: l10n.agreementOpenDisputeCta,
                      variant: AppButtonVariant.outline,
                      size: AppButtonSize.sm,
                      onPressed: _busy
                          ? null
                          : () => _promptTextAndRun(
                              title: l10n.agreementOpenDisputeCta,
                              onSubmit: (reason) => _runAction(
                                (repo) => repo.openDispute(
                                  agreementId: data.id,
                                  expectedVersion: data.version,
                                  reasonCode: 'GENERAL_DISPUTE',
                                  reasonText: reason,
                                  affectsReviews: true,
                                  affectsCapacity: false,
                                  intentId: _uuid.v4(),
                                ),
                              ),
                            ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: BeautySpacing.space12),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l10n.agreementReviewTitle,
                      style: textTheme.titleSmall,
                    ),
                    const SizedBox(height: BeautySpacing.space4),
                    if (data.hasOpenReviewDispute ||
                        data.reviewGateStatus == 'FROZEN_BY_DISPUTE')
                      Text(
                        l10n.agreementReviewFrozen,
                        style: textTheme.bodySmall?.copyWith(
                          color: colors.warning,
                        ),
                      )
                    else
                      Text(
                        l10n.agreementReviewWaiting,
                        style: textTheme.bodySmall,
                      ),
                  ],
                ),
              ),
              if (widget.onReportSafety != null) ...[
                const SizedBox(height: BeautySpacing.space12),
                AppButton(
                  label: l10n.directoryReportCta,
                  variant: AppButtonVariant.outline,
                  onPressed: widget.onReportSafety,
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _ReasonInputDialog extends StatefulWidget {
  const _ReasonInputDialog({required this.title});

  final String title;

  @override
  State<_ReasonInputDialog> createState() => _ReasonInputDialogState();
}

class _ReasonInputDialogState extends State<_ReasonInputDialog> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _ctrl,
        maxLines: 3,
        decoration: InputDecoration(hintText: l10n.agreementReasonHint),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.designCancel),
        ),
        AppButton(
          label: l10n.designSave,
          onPressed: () => Navigator.of(context).pop(_ctrl.text),
        ),
      ],
    );
  }
}
