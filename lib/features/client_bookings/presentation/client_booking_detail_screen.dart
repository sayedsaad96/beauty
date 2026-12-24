import 'package:beauty/core/format/money.dart';
import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/app_toast.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/form_fields.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/client_bookings/data/client_bookings_repository.dart';
import 'package:beauty/features/client_bookings/domain/client_booking_models.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

class ClientBookingDetailScreen extends ConsumerStatefulWidget {
  const ClientBookingDetailScreen({
    required this.bookingId,
    this.onBack,
    this.onRebook,
    this.onWriteReview,
    this.homeVisitSafetyPanelBuilder,
    super.key,
  });

  final String bookingId;
  final VoidCallback? onBack;
  final ValueChanged<ClientBookingDetail>? onRebook;
  final ValueChanged<ClientBookingDetail>? onWriteReview;
  final WidgetBuilder? homeVisitSafetyPanelBuilder;

  @override
  ConsumerState<ClientBookingDetailScreen> createState() =>
      _ClientBookingDetailScreenState();
}

class _ClientBookingDetailScreenState
    extends ConsumerState<ClientBookingDetailScreen> {
  final _uuid = const Uuid();
  AsyncViewStatus _status = AsyncViewStatus.loading;
  ClientBookingDetail? _detail;
  String? _actionError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _status = AsyncViewStatus.loading;
      _actionError = null;
    });
    try {
      final detail = await ref
          .read(clientBookingsRepositoryProvider)
          .fetchBookingDetail(widget.bookingId);
      if (!mounted) return;
      if (detail == null) {
        setState(() => _status = AsyncViewStatus.notFound);
        return;
      }
      setState(() {
        _detail = detail;
        _status = AsyncViewStatus.data;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _status = AsyncViewStatus.error);
    }
  }

  Future<void> _markDepositSent(ClientBookingDetail detail) async {
    final l10n = AppLocalizations.of(context)!;
    final refText = await showDialog<String>(
      context: context,
      builder: (_) => const _DepositReferenceDialog(),
    );
    if (refText == null || !mounted) return;
    final res = await ref
        .read(clientBookingsRepositoryProvider)
        .sendDepositEvent(
          bookingId: detail.id,
          expectedVersion: detail.version,
          event: 'MARKED_SENT',
          reference: refText.trim().isEmpty ? null : refText.trim(),
          intentId: _uuid.v4(),
        );
    if (!mounted) return;
    if (!res.isSuccess) {
      setState(() => _actionError = res.error!.code);
      return;
    }
    AppToast.show(
      context,
      l10n.clientBookingDepositMarkedToast,
      tone: AppToastTone.success,
    );
    await _load();
  }

  Future<void> _openReschedule(ClientBookingDetail detail) async {
    final l10n = AppLocalizations.of(context)!;
    final picked = await showDialog<String>(
      context: context,
      builder: (_) => _RescheduleDialog(initial: detail.scheduledStartAt),
    );
    if (picked == null || !mounted) return;
    final res = await ref
        .read(clientBookingsRepositoryProvider)
        .reschedule(
          bookingId: detail.id,
          expectedVersion: detail.version,
          startAtUtc: picked,
          intentId: _uuid.v4(),
        );
    if (!mounted) return;
    if (!res.isSuccess) {
      setState(() => _actionError = l10n.clientBookingRescheduleFailedKept);
      return;
    }
    await _load();
  }

  Future<void> _cancelBooking(ClientBookingDetail detail) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.clientBookingCancelCta),
        content: Text(l10n.clientBookingCancelConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.designCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.clientBookingCancelCta),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final res = await ref
        .read(clientBookingsRepositoryProvider)
        .cancel(
          bookingId: detail.id,
          expectedVersion: detail.version,
          intentId: _uuid.v4(),
        );
    if (!mounted) return;
    if (!res.isSuccess) {
      setState(() => _actionError = res.error!.code);
      return;
    }
    await _load();
  }

  Future<void> _ackCompletion(ClientBookingDetail detail) async {
    final res = await ref
        .read(clientBookingsRepositoryProvider)
        .acknowledgeCompletion(
          bookingId: detail.id,
          expectedVersion: detail.version,
          intentId: _uuid.v4(),
        );
    if (!mounted) return;
    if (!res.isSuccess) {
      setState(() => _actionError = res.error!.code);
      return;
    }
    await _load();
  }

  Future<void> _reportDispute(ClientBookingDetail detail) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => const _DisputeReasonDialog(),
    );
    if (reason == null || !mounted) return;
    final res = await ref
        .read(clientBookingsRepositoryProvider)
        .reportDispute(
          bookingId: detail.id,
          expectedVersion: detail.version,
          reasonCode: reason,
          intentId: _uuid.v4(),
        );
    if (!mounted) return;
    if (!res.isSuccess) {
      setState(() => _actionError = res.error!.code);
      return;
    }
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = BeautyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppTopBar(
        title: _detail?.code ?? l10n.clientBookingDetailTitle,
        backLabel: widget.onBack == null ? null : l10n.designBack,
        onBack: widget.onBack,
      ),
      body: SafeArea(
        top: false,
        child: AsyncStateView<ClientBookingDetail>(
          status: _status,
          data: _detail,
          onRetry: _load,
          dataBuilder: (context, detail) => ListView(
            padding: const EdgeInsets.all(BeautySpacing.gutter),
            children: [
              if (_actionError != null) ...[
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.dangerContainer,
                    borderRadius: BeautyRadii.md,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(BeautySpacing.space12),
                    child: Text(
                      _actionError!,
                      style: TextStyle(color: colors.danger),
                    ),
                  ),
                ),
                const SizedBox(height: BeautySpacing.space12),
              ],
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(detail.bookingStatus, style: textTheme.titleMedium),
                    const SizedBox(height: BeautySpacing.space4),
                    Text(bookingStatusExplainerAr(detail.bookingStatus)),
                  ],
                ),
              ),
              const SizedBox(height: BeautySpacing.space12),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l10n.clientBookingDepositTitle,
                      style: textTheme.titleSmall,
                    ),
                    const SizedBox(height: BeautySpacing.space4),
                    Text(depositStatusExplainerAr(detail.depositStatus)),
                    if (detail.depositInstructions != null &&
                        detail.depositInstructions!.trim().isNotEmpty) ...[
                      const SizedBox(height: BeautySpacing.space8),
                      Text(detail.depositInstructions!),
                    ],
                    if (detail.canMarkDepositSent) ...[
                      const SizedBox(height: BeautySpacing.space12),
                      AppButton(
                        label: l10n.clientBookingMarkDepositSentCta,
                        onPressed: () => _markDepositSent(detail),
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
                    for (final item in detail.items)
                      Text(
                        '${item.name} × ${item.quantity} — ${formatEgp((item.unitPriceSnapshot * 100).round())}',
                      ),
                    const Divider(),
                    Text(
                      '${l10n.bookingTotalLabel}: ${formatEgp((detail.totalSnapshot * 100).round())}',
                      style: textTheme.titleMedium,
                    ),
                  ],
                ),
              ),
              if (detail.isHomeVisit &&
                  widget.homeVisitSafetyPanelBuilder != null) ...[
                const SizedBox(height: BeautySpacing.space12),
                widget.homeVisitSafetyPanelBuilder!(context),
              ],
              const SizedBox(height: BeautySpacing.space16),
              Wrap(
                spacing: BeautySpacing.space8,
                runSpacing: BeautySpacing.space8,
                children: [
                  if (detail.canReschedule)
                    AppButton(
                      label: l10n.clientBookingRescheduleCta,
                      variant: AppButtonVariant.outline,
                      onPressed: () => _openReschedule(detail),
                    ),
                  if (detail.canCancel)
                    AppButton(
                      label: l10n.clientBookingCancelCta,
                      variant: AppButtonVariant.ghost,
                      onPressed: () => _cancelBooking(detail),
                    ),
                  if (detail.canAckCompletion)
                    AppButton(
                      label: l10n.clientBookingAckCompletionCta,
                      onPressed: () => _ackCompletion(detail),
                    ),
                  if (detail.canReview && widget.onWriteReview != null)
                    AppButton(
                      label: l10n.clientBookingReviewCta,
                      onPressed: () => widget.onWriteReview!(detail),
                    ),
                  if (widget.onRebook != null &&
                      (detail.bookingStatus == 'COMPLETED' ||
                          detail.bookingStatus == 'EXPIRED'))
                    AppButton(
                      label: l10n.homeRebookCta,
                      variant: AppButtonVariant.outline,
                      onPressed: () => widget.onRebook!(detail),
                    ),
                  AppButton(
                    label: l10n.clientBookingDisputeCta,
                    variant: AppButtonVariant.ghost,
                    onPressed: () => _reportDispute(detail),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DepositReferenceDialog extends StatefulWidget {
  const _DepositReferenceDialog();

  @override
  State<_DepositReferenceDialog> createState() =>
      _DepositReferenceDialogState();
}

class _DepositReferenceDialogState extends State<_DepositReferenceDialog> {
  final _refCtrl = TextEditingController();

  @override
  void dispose() {
    _refCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(l10n.clientBookingMarkDepositSentCta),
      content: AppTextField(
        label: l10n.clientBookingDepositReferenceLabel,
        controller: _refCtrl,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.designCancel),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(_refCtrl.text),
          child: Text(l10n.designSave),
        ),
      ],
    );
  }
}

class _RescheduleDialog extends StatefulWidget {
  const _RescheduleDialog({required this.initial});

  final DateTime initial;

  @override
  State<_RescheduleDialog> createState() => _RescheduleDialogState();
}

class _RescheduleDialogState extends State<_RescheduleDialog> {
  late final TextEditingController _isoCtrl;

  @override
  void initState() {
    super.initState();
    _isoCtrl = TextEditingController(
      text: widget.initial
          .add(const Duration(days: 1))
          .toUtc()
          .toIso8601String(),
    );
  }

  @override
  void dispose() {
    _isoCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(l10n.clientBookingRescheduleCta),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(l10n.clientBookingRescheduleKeepOriginalNote),
          const SizedBox(height: BeautySpacing.space12),
          AppTextField(label: 'UTC', controller: _isoCtrl),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.designCancel),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(_isoCtrl.text.trim()),
          child: Text(l10n.designSave),
        ),
      ],
    );
  }
}

class _DisputeReasonDialog extends StatefulWidget {
  const _DisputeReasonDialog();

  @override
  State<_DisputeReasonDialog> createState() => _DisputeReasonDialogState();
}

class _DisputeReasonDialogState extends State<_DisputeReasonDialog> {
  String _reason = disputeReasonCodes.first;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(l10n.clientBookingDisputeCta),
      content: DropdownButtonFormField<String>(
        initialValue: _reason,
        items: [
          for (final code in disputeReasonCodes)
            DropdownMenuItem(value: code, child: Text(code)),
        ],
        onChanged: (v) {
          if (v != null) setState(() => _reason = v);
        },
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.designCancel),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(_reason),
          child: Text(l10n.designSave),
        ),
      ],
    );
  }
}
