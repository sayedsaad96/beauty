import 'package:beauty/core/format/money.dart';
import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/booking_admin/data/booking_admin_repository.dart';
import 'package:beauty/features/booking_admin/domain/booking_admin_models.dart';
import 'package:beauty/features/brand_profile/data/brand_profile_repository.dart';
import 'package:beauty/features/client_bookings/domain/client_booking_models.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

class BusinessBookingDetailScreen extends ConsumerStatefulWidget {
  const BusinessBookingDetailScreen({
    required this.brandId,
    required this.bookingId,
    this.homeVisitSafetyPanelBuilder,
    this.onBack,
    super.key,
  });

  final String brandId;
  final String bookingId;
  final WidgetBuilder? homeVisitSafetyPanelBuilder;
  final VoidCallback? onBack;

  @override
  ConsumerState<BusinessBookingDetailScreen> createState() =>
      _BusinessBookingDetailScreenState();
}

class _BusinessBookingDetailScreenState
    extends ConsumerState<BusinessBookingDetailScreen> {
  final _uuid = const Uuid();
  AsyncViewStatus _status = AsyncViewStatus.loading;
  BusinessBookingDetail? _detail;
  String? _error;
  String? _notice;
  bool _busyAction = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool preserveNotice = false}) async {
    setState(() {
      _status = AsyncViewStatus.loading;
      _error = null;
      if (!preserveNotice) _notice = null;
    });
    try {
      final d = await ref
          .read(bookingAdminRepositoryProvider)
          .fetchDetail(widget.brandId, widget.bookingId);
      if (!mounted) return;
      if (d == null) {
        setState(() => _status = AsyncViewStatus.notFound);
        return;
      }
      setState(() {
        _detail = d;
        _status = AsyncViewStatus.data;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _status = AsyncViewStatus.error);
    }
  }

  Future<bool> _confirmDestructive(String title) async {
    final l10n = AppLocalizations.of(context)!;
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.designCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(title),
          ),
        ],
      ),
    );
    return ok == true;
  }

  Future<void> _run(BookingAdminAction action, BusinessBookingDetail d) async {
    if (_busyAction) return;
    setState(() {
      _busyAction = true;
      _error = null;
      _notice = null;
    });
    try {
      final l10n = AppLocalizations.of(context)!;
      final repo = ref.read(bookingAdminRepositoryProvider);
      final res = switch (action) {
        BookingAdminAction.confirm => await repo.confirm(
          bookingId: d.id,
          expectedVersion: d.version,
          intentId: _uuid.v4(),
        ),
        BookingAdminAction.reject =>
          await _confirmDestructive(l10n.bookingAdminRejectCta)
              ? await repo.reject(
                  bookingId: d.id,
                  expectedVersion: d.version,
                  reasonCode: 'UNAVAILABLE',
                  intentId: _uuid.v4(),
                )
              : null,
        BookingAdminAction.cancel =>
          await _confirmDestructive(l10n.clientBookingCancelCta)
              ? await repo.cancel(
                  bookingId: d.id,
                  expectedVersion: d.version,
                  reasonCode: 'BRAND_CANCELLED',
                  intentId: _uuid.v4(),
                )
              : null,
        BookingAdminAction.complete => await repo.complete(
          bookingId: d.id,
          expectedVersion: d.version,
          intentId: _uuid.v4(),
        ),
        BookingAdminAction.markNoShow =>
          await _confirmDestructive(l10n.bookingAdminNoShowCta)
              ? await repo.markNoShow(
                  bookingId: d.id,
                  expectedVersion: d.version,
                  intentId: _uuid.v4(),
                )
              : null,
        BookingAdminAction.verifyDeposit => await repo.depositEvent(
          bookingId: d.id,
          expectedVersion: d.version,
          event: 'VERIFIED_MANUALLY',
          intentId: _uuid.v4(),
        ),
        BookingAdminAction.markDepositFailed => await repo.depositEvent(
          bookingId: d.id,
          expectedVersion: d.version,
          event: 'FAILED_OR_DISPUTED',
          intentId: _uuid.v4(),
        ),
        BookingAdminAction.markRefundPending => await repo.refundEvent(
          bookingId: d.id,
          expectedVersion: d.version,
          event: 'REFUND_PENDING',
          disputeId: d.resolvedRefundDisputeId,
          intentId: _uuid.v4(),
        ),
        BookingAdminAction.markRefunded => await repo.refundEvent(
          bookingId: d.id,
          expectedVersion: d.version,
          event: 'REFUNDED',
          disputeId: d.resolvedRefundDisputeId,
          intentId: _uuid.v4(),
        ),
        BookingAdminAction.whatsappReminder => await () async {
          final phone = d.customerPhone?.replaceAll(RegExp(r'[^0-9]'), '');
          if (phone != null && phone.isNotEmpty) {
            await ref.read(externalUrlLauncherProvider)(
              Uri.parse('https://wa.me/$phone'),
            );
          }
          return null;
        }(),
        _ => null,
      };
      if (res == null || !mounted) return;
      if (!res.isSuccess) {
        final err = res.error!;
        if (err.code == 'HOLD_EXPIRED' ||
            err.nextAction == 'REBOOK_OR_REFUND') {
          setState(
            () => _notice = l10n.bookingAdminLateDepositHoldExpiredNotice,
          );
          await _load(preserveNotice: true);
          return;
        }
        setState(() => _error = err.code);
        return;
      }
      await _load();
    } finally {
      if (mounted) setState(() => _busyAction = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = BeautyTokens.of(context);
    return Scaffold(
      appBar: AppTopBar(
        title: _detail?.code ?? l10n.clientBookingDetailTitle,
        backLabel: widget.onBack == null ? null : l10n.designBack,
        onBack: widget.onBack,
      ),
      body: SafeArea(
        top: false,
        child: AsyncStateView<BusinessBookingDetail>(
          status: _status,
          data: _detail,
          onRetry: _load,
          dataBuilder: (context, d) {
            final actions = d.allowedActions;
            return ListView(
              padding: const EdgeInsets.all(BeautySpacing.gutter),
              children: [
                if (_notice != null) ...[
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.warningContainer,
                      borderRadius: BeautyRadii.md,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(BeautySpacing.space12),
                      child: Text(
                        _notice!,
                        style: TextStyle(color: colors.warning),
                      ),
                    ),
                  ),
                  const SizedBox(height: BeautySpacing.space12),
                ],
                if (_error != null) ...[
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.dangerContainer,
                      borderRadius: BeautyRadii.md,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(BeautySpacing.space12),
                      child: Text(
                        _error!,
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
                      Text(
                        d.bookingStatus,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text('${d.bookingOrigin} · ${d.customerRelationship}'),
                      if (d.showHomeAddress) ...[
                        const SizedBox(height: BeautySpacing.space8),
                        Text(d.addressText!),
                      ],
                    ],
                  ),
                ),
                if (d.canVerifyDeposits) ...[
                  const SizedBox(height: BeautySpacing.space12),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          l10n.clientBookingDepositTitle,
                          style: Theme.of(context).textTheme.titleSmall,
                        ),
                        const SizedBox(height: BeautySpacing.space4),
                        Text(depositStatusExplainerAr(d.depositStatus)),
                        if (d.depositAmountSnapshot > 0) ...[
                          const SizedBox(height: BeautySpacing.space4),
                          Text(
                            '${l10n.bookingDepositLabel}: ${formatEgp((d.depositAmountSnapshot * 100).round())}',
                          ),
                        ],
                        if (d.paymentReference != null &&
                            d.paymentReference!.trim().isNotEmpty) ...[
                          const SizedBox(height: BeautySpacing.space4),
                          Text(d.paymentReference!),
                        ],
                      ],
                    ),
                  ),
                ],
                if (d.locationMode == 'CLIENT_HOME' &&
                    widget.homeVisitSafetyPanelBuilder != null) ...[
                  const SizedBox(height: BeautySpacing.space12),
                  widget.homeVisitSafetyPanelBuilder!(context),
                ],
                const SizedBox(height: BeautySpacing.space16),
                Wrap(
                  spacing: BeautySpacing.space8,
                  runSpacing: BeautySpacing.space8,
                  children: [
                    if (actions.contains(BookingAdminAction.confirm))
                      AppButton(
                        label: l10n.bookingAdminConfirmCta,
                        onPressed: _busyAction
                            ? null
                            : () => _run(BookingAdminAction.confirm, d),
                      ),
                    if (actions.contains(BookingAdminAction.reject))
                      AppButton(
                        label: l10n.bookingAdminRejectCta,
                        variant: AppButtonVariant.outline,
                        onPressed: _busyAction
                            ? null
                            : () => _run(BookingAdminAction.reject, d),
                      ),
                    if (actions.contains(BookingAdminAction.verifyDeposit))
                      AppButton(
                        label: l10n.bookingAdminVerifyDepositCta,
                        variant: AppButtonVariant.outline,
                        onPressed: _busyAction
                            ? null
                            : () => _run(BookingAdminAction.verifyDeposit, d),
                      ),
                    if (actions.contains(BookingAdminAction.markDepositFailed))
                      AppButton(
                        label: l10n.bookingAdminDepositFailedCta,
                        variant: AppButtonVariant.ghost,
                        onPressed: _busyAction
                            ? null
                            : () =>
                                  _run(BookingAdminAction.markDepositFailed, d),
                      ),
                    if (actions.contains(BookingAdminAction.markRefundPending))
                      AppButton(
                        label: l10n.bookingAdminMarkRefundPendingCta,
                        variant: AppButtonVariant.outline,
                        onPressed: _busyAction
                            ? null
                            : () =>
                                  _run(BookingAdminAction.markRefundPending, d),
                      ),
                    if (actions.contains(BookingAdminAction.markRefunded))
                      AppButton(
                        label: l10n.bookingAdminMarkRefundedCta,
                        variant: AppButtonVariant.outline,
                        onPressed: _busyAction
                            ? null
                            : () => _run(BookingAdminAction.markRefunded, d),
                      ),
                    if (actions.contains(BookingAdminAction.complete))
                      AppButton(
                        label: l10n.bookingAdminCompleteCta,
                        onPressed: _busyAction
                            ? null
                            : () => _run(BookingAdminAction.complete, d),
                      ),
                    if (actions.contains(BookingAdminAction.markNoShow))
                      AppButton(
                        label: l10n.bookingAdminNoShowCta,
                        variant: AppButtonVariant.ghost,
                        onPressed: _busyAction
                            ? null
                            : () => _run(BookingAdminAction.markNoShow, d),
                      ),
                    if (actions.contains(BookingAdminAction.cancel))
                      AppButton(
                        label: l10n.clientBookingCancelCta,
                        variant: AppButtonVariant.ghost,
                        onPressed: _busyAction
                            ? null
                            : () => _run(BookingAdminAction.cancel, d),
                      ),
                    if (actions.contains(BookingAdminAction.whatsappReminder))
                      AppButton(
                        label: l10n.brandProfileWhatsappCta,
                        variant: AppButtonVariant.outline,
                        onPressed: _busyAction
                            ? null
                            : () =>
                                  _run(BookingAdminAction.whatsappReminder, d),
                      ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
