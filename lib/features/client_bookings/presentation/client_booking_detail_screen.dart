import 'dart:async';

import 'package:beauty/core/format/money.dart';
import 'package:beauty/core/time/cairo_time.dart';
import 'package:beauty/core/time/date_formatters.dart';
import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/app_toast.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/form_fields.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/booking/domain/booking_models.dart';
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
    this.clock,
    super.key,
  });

  final String bookingId;
  final VoidCallback? onBack;
  final ValueChanged<ClientBookingDetail>? onRebook;
  final ValueChanged<ClientBookingDetail>? onWriteReview;
  final WidgetBuilder? homeVisitSafetyPanelBuilder;
  final DateTime Function()? clock;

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
  Timer? _holdExpiryTimer;

  DateTime get _now => (widget.clock ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _holdExpiryTimer?.cancel();
    super.dispose();
  }

  void _scheduleHoldExpiryTimer(ClientBookingDetail detail) {
    _holdExpiryTimer?.cancel();
    final expiresAt = detail.depositHoldExpiresAt;
    if (detail.bookingStatus != 'AWAITING_DEPOSIT' || expiresAt == null) return;
    final remaining = expiresAt.toUtc().difference(_now.toUtc());
    if (remaining <= Duration.zero) return;
    _holdExpiryTimer = Timer(remaining, () {
      if (mounted) setState(() {});
    });
  }

  Future<void> _load() async {
    _holdExpiryTimer?.cancel();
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
      _scheduleHoldExpiryTimer(detail);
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

  Future<void> _acknowledgeRefund(ClientBookingDetail detail) async {
    final res = await ref
        .read(clientBookingsRepositoryProvider)
        .acknowledgeRefund(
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

  Future<void> _openReschedule(ClientBookingDetail detail) async {
    final l10n = AppLocalizations.of(context)!;
    final picked = await showDialog<String>(
      context: context,
      builder: (_) => _RescheduleDialog(
        detail: detail,
        loadSlots: (dateIso) => ref
            .read(clientBookingsRepositoryProvider)
            .fetchRescheduleSlots(detail: detail, dateIso: dateIso),
        now: _now,
      ),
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
                    if (detail.depositAmountSnapshot > 0) ...[
                      const SizedBox(height: BeautySpacing.space4),
                      Text(
                        '${l10n.bookingDepositLabel}: ${formatEgp((detail.depositAmountSnapshot * 100).round())}',
                      ),
                    ],
                    if (detail.bookingStatus == 'AWAITING_DEPOSIT' &&
                        detail.isDepositHoldExpired(_now)) ...[
                      const SizedBox(height: BeautySpacing.space8),
                      Text(
                        l10n.clientBookingDepositHoldExpiredNotice,
                        style: TextStyle(color: colors.warning),
                      ),
                    ],
                    if (detail.showDepositInstructionsAt(_now)) ...[
                      const SizedBox(height: BeautySpacing.space8),
                      Text(detail.depositInstructions!),
                    ],
                    if (detail.canMarkDepositSentAt(_now)) ...[
                      const SizedBox(height: BeautySpacing.space12),
                      AppButton(
                        label: l10n.clientBookingMarkDepositSentCta,
                        onPressed: () => _markDepositSent(detail),
                      ),
                    ],
                    if (detail.canAcknowledgeRefund) ...[
                      const SizedBox(height: BeautySpacing.space12),
                      AppButton(
                        label: l10n.clientBookingAckRefundCta,
                        onPressed: () => _acknowledgeRefund(detail),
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
  const _RescheduleDialog({
    required this.detail,
    required this.loadSlots,
    required this.now,
  });

  final ClientBookingDetail detail;
  final Future<List<BookingPreviewSlot>> Function(String dateIso) loadSlots;
  final DateTime now;

  @override
  State<_RescheduleDialog> createState() => _RescheduleDialogState();
}

class _RescheduleDialogState extends State<_RescheduleDialog> {
  late DateTime _selectedDateUtc;
  List<BookingPreviewSlot> _slots = const [];
  BookingPreviewSlot? _selectedSlot;
  bool _loading = false;

  String get _timeZone => widget.detail.branchTimezone;

  @override
  void initState() {
    super.initState();
    final baseLocal = toBranchTime(
      widget.detail.scheduledStartAt.toUtc(),
      timeZone: _timeZone,
    );
    final nextLocal = DateTime(
      baseLocal.year,
      baseLocal.month,
      baseLocal.day + 1,
    );
    _selectedDateUtc = branchLocalToUtc(
      year: nextLocal.year,
      month: nextLocal.month,
      day: nextLocal.day,
      hour: 12,
      minute: 0,
      timeZone: _timeZone,
    );
    _fetchSlots();
  }

  Future<void> _fetchSlots() async {
    setState(() {
      _loading = true;
      _selectedSlot = null;
    });
    final dateIso = formatBranchIsoDate(_selectedDateUtc, timeZone: _timeZone);
    final slots = await widget.loadSlots(dateIso);
    if (!mounted) return;
    setState(() {
      _slots = slots;
      _loading = false;
    });
  }

  Future<void> _pickDate() async {
    final nowLocal = toBranchTime(widget.now.toUtc(), timeZone: _timeZone);
    final currentLocal = toBranchTime(_selectedDateUtc, timeZone: _timeZone);
    final firstDate = DateTime(nowLocal.year, nowLocal.month, nowLocal.day);
    final initialDate = currentLocal.isBefore(firstDate)
        ? firstDate
        : DateTime(currentLocal.year, currentLocal.month, currentLocal.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: firstDate,
      lastDate: firstDate.add(const Duration(days: 120)),
    );
    if (picked == null || !mounted) return;
    setState(() {
      _selectedDateUtc = branchLocalToUtc(
        year: picked.year,
        month: picked.month,
        day: picked.day,
        hour: 12,
        minute: 0,
        timeZone: _timeZone,
      );
    });
    await _fetchSlots();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final dateLabel = formatBranchIsoDate(
      _selectedDateUtc,
      timeZone: _timeZone,
    );
    return AlertDialog(
      title: Text(l10n.clientBookingRescheduleCta),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(l10n.clientBookingRescheduleKeepOriginalNote),
              const SizedBox(height: BeautySpacing.space12),
              OutlinedButton(
                onPressed: _pickDate,
                child: Text(
                  '${l10n.clientBookingReschedulePickDate}: $dateLabel',
                ),
              ),
              const SizedBox(height: BeautySpacing.space12),
              if (_loading)
                const Center(child: CircularProgressIndicator())
              else if (_slots.isEmpty)
                Text(l10n.clientBookingRescheduleNoSlots)
              else
                for (final slot in _slots) ...[
                  ChoiceChip(
                    label: Text(
                      formatBranchSlotRange(
                        startUtc: DateTime.parse(slot.startAtUtc).toUtc(),
                        endUtc: DateTime.parse(slot.endAtUtc).toUtc(),
                        timeZone: _timeZone,
                      ),
                    ),
                    selected: _selectedSlot?.startAtUtc == slot.startAtUtc,
                    onSelected: (_) => setState(() => _selectedSlot = slot),
                  ),
                  const SizedBox(height: BeautySpacing.space8),
                ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.designCancel),
        ),
        TextButton(
          onPressed: _selectedSlot == null
              ? null
              : () => Navigator.of(context).pop(_selectedSlot!.startAtUtc),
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
