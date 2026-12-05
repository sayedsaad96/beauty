import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

enum PillTone { positive, warning, danger, neutral }

sealed class PillStatus {
  String get code;
  PillTone get tone;
  String label(AppLocalizations l10n);

  static T? fromCode<T extends PillStatus>(Iterable<T> values, String? code) {
    for (final value in values) {
      if (value.code == code) return value;
    }
    return null;
  }
}

enum BookingStatus implements PillStatus {
  requested('REQUESTED', PillTone.warning),
  awaitingDeposit('AWAITING_DEPOSIT', PillTone.warning),
  confirmed('CONFIRMED', PillTone.positive),
  completed('COMPLETED', PillTone.positive),
  rejected('REJECTED', PillTone.danger),
  expired('EXPIRED', PillTone.neutral),
  cancelledByClient('CANCELLED_BY_CLIENT', PillTone.danger),
  cancelledByBusiness('CANCELLED_BY_BUSINESS', PillTone.danger),
  noShow('NO_SHOW', PillTone.danger);

  const BookingStatus(this.code, this.tone);

  @override
  final String code;
  @override
  final PillTone tone;

  @override
  String label(AppLocalizations l10n) => switch (this) {
    requested => l10n.bookingStatus_REQUESTED,
    awaitingDeposit => l10n.bookingStatus_AWAITING_DEPOSIT,
    confirmed => l10n.bookingStatus_CONFIRMED,
    completed => l10n.bookingStatus_COMPLETED,
    rejected => l10n.bookingStatus_REJECTED,
    expired => l10n.bookingStatus_EXPIRED,
    cancelledByClient => l10n.bookingStatus_CANCELLED_BY_CLIENT,
    cancelledByBusiness => l10n.bookingStatus_CANCELLED_BY_BUSINESS,
    noShow => l10n.bookingStatus_NO_SHOW,
  };
}

enum DepositStatus implements PillStatus {
  notRequired('NOT_REQUIRED', PillTone.neutral),
  required('REQUIRED', PillTone.warning),
  instructionsShown('INSTRUCTIONS_SHOWN', PillTone.warning),
  markedSent('MARKED_SENT', PillTone.warning),
  verifiedManually('VERIFIED_MANUALLY', PillTone.positive),
  failedOrDisputed('FAILED_OR_DISPUTED', PillTone.danger),
  refundPending('REFUND_PENDING', PillTone.warning),
  refunded('REFUNDED', PillTone.positive);

  const DepositStatus(this.code, this.tone);

  @override
  final String code;
  @override
  final PillTone tone;

  @override
  String label(AppLocalizations l10n) => switch (this) {
    notRequired => l10n.depositStatus_NOT_REQUIRED,
    required => l10n.depositStatus_REQUIRED,
    instructionsShown => l10n.depositStatus_INSTRUCTIONS_SHOWN,
    markedSent => l10n.depositStatus_MARKED_SENT,
    verifiedManually => l10n.depositStatus_VERIFIED_MANUALLY,
    failedOrDisputed => l10n.depositStatus_FAILED_OR_DISPUTED,
    refundPending => l10n.depositStatus_REFUND_PENDING,
    refunded => l10n.depositStatus_REFUNDED,
  };
}

enum AgreementStatus implements PillStatus {
  draft('DRAFT', PillTone.neutral),
  awaitingApprovals('AWAITING_APPROVALS', PillTone.warning),
  awaitingVerification('AWAITING_VERIFICATION', PillTone.warning),
  readyToConfirm('READY_TO_CONFIRM', PillTone.warning),
  confirmed('CONFIRMED', PillTone.positive),
  cancelled('CANCELLED', PillTone.danger),
  disputed('DISPUTED', PillTone.danger);

  const AgreementStatus(this.code, this.tone);

  @override
  final String code;
  @override
  final PillTone tone;

  @override
  String label(AppLocalizations l10n) => switch (this) {
    draft => l10n.agreementStatus_DRAFT,
    awaitingApprovals => l10n.agreementStatus_AWAITING_APPROVALS,
    awaitingVerification => l10n.agreementStatus_AWAITING_VERIFICATION,
    readyToConfirm => l10n.agreementStatus_READY_TO_CONFIRM,
    confirmed => l10n.agreementStatus_CONFIRMED,
    cancelled => l10n.agreementStatus_CANCELLED,
    disputed => l10n.agreementStatus_DISPUTED,
  };
}

enum SessionStatus implements PillStatus {
  scheduled('SCHEDULED', PillTone.neutral),
  sessionCompleted('SESSION_COMPLETED', PillTone.positive),
  cancelled('CANCELLED', PillTone.danger);

  const SessionStatus(this.code, this.tone);

  @override
  final String code;
  @override
  final PillTone tone;

  @override
  String label(AppLocalizations l10n) => switch (this) {
    scheduled => l10n.sessionStatus_SCHEDULED,
    sessionCompleted => l10n.sessionStatus_SESSION_COMPLETED,
    cancelled => l10n.sessionStatus_CANCELLED,
  };
}

enum FulfillmentStatus implements PillStatus {
  open('OPEN', PillTone.neutral),
  deliveryPending('DELIVERY_PENDING', PillTone.warning),
  fulfilled('FULFILLED', PillTone.positive),
  disputed('DISPUTED', PillTone.danger),
  closedByResolution('CLOSED_BY_RESOLUTION', PillTone.neutral);

  const FulfillmentStatus(this.code, this.tone);

  @override
  final String code;
  @override
  final PillTone tone;

  @override
  String label(AppLocalizations l10n) => switch (this) {
    open => l10n.fulfillmentStatus_OPEN,
    deliveryPending => l10n.fulfillmentStatus_DELIVERY_PENDING,
    fulfilled => l10n.fulfillmentStatus_FULFILLED,
    disputed => l10n.fulfillmentStatus_DISPUTED,
    closedByResolution => l10n.fulfillmentStatus_CLOSED_BY_RESOLUTION,
  };
}

enum PaymentStatus implements PillStatus {
  notApplicable('NOT_APPLICABLE', PillTone.neutral),
  awaitingPayment('AWAITING_PAYMENT', PillTone.warning),
  markedSent('MARKED_SENT', PillTone.warning),
  receivedConfirmed('RECEIVED_CONFIRMED', PillTone.positive),
  disputed('DISPUTED', PillTone.danger),
  refundPending('REFUND_PENDING', PillTone.warning),
  refunded('REFUNDED', PillTone.positive);

  const PaymentStatus(this.code, this.tone);

  @override
  final String code;
  @override
  final PillTone tone;

  @override
  String label(AppLocalizations l10n) => switch (this) {
    notApplicable => l10n.paymentStatus_NOT_APPLICABLE,
    awaitingPayment => l10n.paymentStatus_AWAITING_PAYMENT,
    markedSent => l10n.paymentStatus_MARKED_SENT,
    receivedConfirmed => l10n.paymentStatus_RECEIVED_CONFIRMED,
    disputed => l10n.paymentStatus_DISPUTED,
    refundPending => l10n.paymentStatus_REFUND_PENDING,
    refunded => l10n.paymentStatus_REFUNDED,
  };
}

enum DeliverableStatus implements PillStatus {
  awaitingDelivery('AWAITING_DELIVERY', PillTone.warning),
  linkSubmitted('LINK_SUBMITTED', PillTone.warning),
  received('RECEIVED', PillTone.positive),
  revisionRequested('REVISION_REQUESTED', PillTone.warning),
  disputed('DISPUTED', PillTone.danger),
  waived('WAIVED', PillTone.neutral);

  const DeliverableStatus(this.code, this.tone);

  @override
  final String code;
  @override
  final PillTone tone;

  @override
  String label(AppLocalizations l10n) => switch (this) {
    awaitingDelivery => l10n.deliverableStatus_AWAITING_DELIVERY,
    linkSubmitted => l10n.deliverableStatus_LINK_SUBMITTED,
    received => l10n.deliverableStatus_RECEIVED,
    revisionRequested => l10n.deliverableStatus_REVISION_REQUESTED,
    disputed => l10n.deliverableStatus_DISPUTED,
    waived => l10n.deliverableStatus_WAIVED,
  };
}

enum DisputeStatus implements PillStatus {
  none('NONE', PillTone.neutral),
  open('OPEN', PillTone.warning),
  underReview('UNDER_REVIEW', PillTone.warning),
  resolved('RESOLVED', PillTone.positive),
  rejected('REJECTED', PillTone.danger);

  const DisputeStatus(this.code, this.tone);

  @override
  final String code;
  @override
  final PillTone tone;

  @override
  String label(AppLocalizations l10n) => switch (this) {
    none => l10n.disputeStatus_NONE,
    open => l10n.disputeStatus_OPEN,
    underReview => l10n.disputeStatus_UNDER_REVIEW,
    resolved => l10n.disputeStatus_RESOLVED,
    rejected => l10n.disputeStatus_REJECTED,
  };
}

enum CastingStatus implements PillStatus {
  draft('DRAFT', PillTone.neutral),
  published('PUBLISHED', PillTone.positive),
  closed('CLOSED', PillTone.neutral),
  cancelled('CANCELLED', PillTone.danger);

  const CastingStatus(this.code, this.tone);

  @override
  final String code;
  @override
  final PillTone tone;

  @override
  String label(AppLocalizations l10n) => switch (this) {
    draft => l10n.castingStatus_DRAFT,
    published => l10n.castingStatus_PUBLISHED,
    closed => l10n.castingStatus_CLOSED,
    cancelled => l10n.castingStatus_CANCELLED,
  };
}

enum ApplicationStatus implements PillStatus {
  submitted('SUBMITTED', PillTone.warning),
  shortlisted('SHORTLISTED', PillTone.warning),
  offered('OFFERED', PillTone.warning),
  counterProposed('COUNTER_PROPOSED', PillTone.warning),
  declined('DECLINED', PillTone.danger),
  withdrawn('WITHDRAWN', PillTone.neutral),
  expired('EXPIRED', PillTone.neutral),
  accepted('ACCEPTED', PillTone.positive);

  const ApplicationStatus(this.code, this.tone);

  @override
  final String code;
  @override
  final PillTone tone;

  @override
  String label(AppLocalizations l10n) => switch (this) {
    submitted => l10n.applicationStatus_SUBMITTED,
    shortlisted => l10n.applicationStatus_SHORTLISTED,
    offered => l10n.applicationStatus_OFFERED,
    counterProposed => l10n.applicationStatus_COUNTER_PROPOSED,
    declined => l10n.applicationStatus_DECLINED,
    withdrawn => l10n.applicationStatus_WITHDRAWN,
    expired => l10n.applicationStatus_EXPIRED,
    accepted => l10n.applicationStatus_ACCEPTED,
  };
}

enum ModelEligibilityState implements PillStatus {
  pendingReview('PENDING_REVIEW', PillTone.warning),
  additionalEvidenceRequired('ADDITIONAL_EVIDENCE_REQUIRED', PillTone.neutral),
  eligible('ELIGIBLE', PillTone.positive),
  ineligible('INELIGIBLE', PillTone.danger);

  const ModelEligibilityState(this.code, this.tone);

  @override
  final String code;
  @override
  final PillTone tone;

  @override
  String label(AppLocalizations l10n) => switch (this) {
    pendingReview => l10n.modelEligibilityState_PENDING_REVIEW,
    additionalEvidenceRequired =>
      l10n.modelEligibilityState_ADDITIONAL_EVIDENCE_REQUIRED,
    eligible => l10n.modelEligibilityState_ELIGIBLE,
    ineligible => l10n.modelEligibilityState_INELIGIBLE,
  };
}

enum GrantStatus implements PillStatus {
  active('ACTIVE', PillTone.positive),
  expired('EXPIRED', PillTone.neutral),
  revoked('REVOKED', PillTone.danger);

  const GrantStatus(this.code, this.tone);

  @override
  final String code;
  @override
  final PillTone tone;

  @override
  String label(AppLocalizations l10n) => switch (this) {
    active => l10n.grantStatus_ACTIVE,
    expired => l10n.grantStatus_EXPIRED,
    revoked => l10n.grantStatus_REVOKED,
  };
}

enum BookingOrigin implements PillStatus {
  marketplaceDiscovery('MARKETPLACE_DISCOVERY', PillTone.neutral),
  brandShareLink('BRAND_SHARE_LINK', PillTone.neutral),
  manualExternal('MANUAL_EXTERNAL', PillTone.neutral),
  unknown('UNKNOWN', PillTone.neutral);

  const BookingOrigin(this.code, this.tone);

  @override
  final String code;
  @override
  final PillTone tone;

  @override
  String label(AppLocalizations l10n) => switch (this) {
    marketplaceDiscovery => l10n.bookingOrigin_MARKETPLACE_DISCOVERY,
    brandShareLink => l10n.bookingOrigin_BRAND_SHARE_LINK,
    manualExternal => l10n.bookingOrigin_MANUAL_EXTERNAL,
    unknown => l10n.bookingOrigin_UNKNOWN,
  };
}

enum CustomerRelationship implements PillStatus {
  newCustomer('NEW', PillTone.neutral),
  returning('RETURNING', PillTone.positive),
  unknown('UNKNOWN', PillTone.neutral);

  const CustomerRelationship(this.code, this.tone);

  @override
  final String code;
  @override
  final PillTone tone;

  @override
  String label(AppLocalizations l10n) => switch (this) {
    newCustomer => l10n.customerRelationship_NEW,
    returning => l10n.customerRelationship_RETURNING,
    unknown => l10n.customerRelationship_UNKNOWN,
  };
}

class StatusPill extends StatelessWidget {
  const StatusPill({required this.status, super.key});
  final PillStatus? status;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return _Pill(
      label: status?.label(l10n) ?? l10n.designStatusUnknown,
      tone: status?.tone ?? PillTone.neutral,
    );
  }
}

class BookingStatusPill extends StatusPill {
  const BookingStatusPill({required BookingStatus? status, super.key})
    : super(status: status);
}

class DepositStatusPill extends StatusPill {
  const DepositStatusPill({required DepositStatus? status, super.key})
    : super(status: status);
}

class AgreementStatusPill extends StatusPill {
  const AgreementStatusPill({required AgreementStatus? status, super.key})
    : super(status: status);
}

class SessionStatusPill extends StatusPill {
  const SessionStatusPill({required SessionStatus? status, super.key})
    : super(status: status);
}

class FulfillmentStatusPill extends StatusPill {
  const FulfillmentStatusPill({required FulfillmentStatus? status, super.key})
    : super(status: status);
}

class PaymentStatusPill extends StatusPill {
  const PaymentStatusPill({required PaymentStatus? status, super.key})
    : super(status: status);
}

class DeliverableStatusPill extends StatusPill {
  const DeliverableStatusPill({required DeliverableStatus? status, super.key})
    : super(status: status);
}

class DisputeStatusPill extends StatusPill {
  const DisputeStatusPill({required DisputeStatus? status, super.key})
    : super(status: status);
}

class ApplicationStatusPill extends StatusPill {
  const ApplicationStatusPill({required ApplicationStatus? status, super.key})
    : super(status: status);
}

class EligibilityPill extends StatusPill {
  const EligibilityPill({required ModelEligibilityState? status, super.key})
    : super(status: status);
}

class GrantStatusPill extends StatusPill {
  const GrantStatusPill({required GrantStatus? status, super.key})
    : super(status: status);
}

class OriginChip extends StatusPill {
  const OriginChip({required BookingOrigin? status, super.key})
    : super(status: status);
}

class RelationshipChip extends StatusPill {
  const RelationshipChip({required CustomerRelationship? status, super.key})
    : super(status: status);
}

class CastingStatusPill extends StatelessWidget {
  const CastingStatusPill({
    required this.status,
    this.filled = false,
    super.key,
  });
  final CastingStatus? status;
  final bool filled;

  @override
  Widget build(BuildContext context) =>
      filled && status == CastingStatus.published
      ? _Pill(
          label: AppLocalizations.of(context)!.designCastingFilled,
          tone: PillTone.warning,
        )
      : StatusPill(status: status);
}

class _Pill extends StatelessWidget {
  const _Pill({required this.label, required this.tone});
  final String label;
  final PillTone tone;

  @override
  Widget build(BuildContext context) {
    final colors = BeautyTokens.of(context);
    final (background, foreground) = switch (tone) {
      PillTone.positive => (colors.successContainer, colors.success),
      PillTone.warning => (colors.warningContainer, colors.warning),
      PillTone.danger => (colors.dangerContainer, colors.danger),
      PillTone.neutral => (colors.surfaceMuted, colors.onSurface),
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        borderRadius: BeautyRadii.pill,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: BeautySpacing.space12,
          vertical: BeautySpacing.space4,
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelSmall
              ?.copyWith(color: foreground),
        ),
      ),
    );
  }
}
