import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Pure eligibility matrix for P1-04 marketplace commission (`MARKETPLACE_COMMISSION`,
/// default OFF · FR-BO12, FR-M03, PD-20, AT-19).
/// Manual, share-link, unknown, returning, or unaccepted-policy bookings never incur a fee.
bool isCommissionEligible({
  required String bookingOrigin,
  required String customerRelationship,
  required String attributionConfidence,
  required bool acceptedFeePolicyVersion,
}) =>
    bookingOrigin == 'MARKETPLACE_DISCOVERY' &&
    customerRelationship == 'NEW' &&
    (attributionConfidence == 'HIGH' || attributionConfidence == 'MEDIUM') &&
    acceptedFeePolicyVersion;

class CommissionEntry {
  const CommissionEntry({
    required this.id,
    required this.bookingCode,
    required this.bookingOrigin,
    required this.customerRelationship,
    required this.attributionConfidence,
    required this.acceptedFeePolicyVersion,
    this.disputed = false,
    this.feeAmountEgp,
    this.ledgerStatus,
  });

  final String id;
  final String bookingCode;
  final String bookingOrigin;
  final String customerRelationship;
  final String attributionConfidence;
  final bool acceptedFeePolicyVersion;
  final bool disputed;
  final double? feeAmountEgp;
  final String? ledgerStatus;

  bool get eligible => isCommissionEligible(
    bookingOrigin: bookingOrigin,
    customerRelationship: customerRelationship,
    attributionConfidence: attributionConfidence,
    acceptedFeePolicyVersion: acceptedFeePolicyVersion,
  );
}

final commissionEntriesProvider = Provider<List<CommissionEntry>>(
  (ref) => const [],
);
