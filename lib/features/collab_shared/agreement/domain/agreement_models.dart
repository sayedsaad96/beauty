import 'package:beauty/features/collab_shared/terms_editor/domain/terms_models.dart';

class AgreementVersionItem {
  const AgreementVersionItem({
    required this.id,
    required this.versionNo,
    this.terms,
    this.createdAt,
  });

  final String id;
  final int versionNo;
  final CollaborationTermsDraft? terms;
  final DateTime? createdAt;

  factory AgreementVersionItem.fromJson(Map<dynamic, dynamic> json) {
    final rawTerms = json['terms'];
    return AgreementVersionItem(
      id: json['id'] as String? ?? '',
      versionNo: (json['version_no'] as num?)?.toInt() ?? 1,
      terms: rawTerms is Map<dynamic, dynamic>
          ? CollaborationTermsDraft.fromJson(rawTerms)
          : null,
      createdAt: DateTime.tryParse(json['created_at'] as String? ?? ''),
    );
  }
}

class AgreementSignatureItem {
  const AgreementSignatureItem({required this.party, required this.signedAt});

  final String party;
  final DateTime signedAt;

  factory AgreementSignatureItem.fromJson(Map<dynamic, dynamic> json) =>
      AgreementSignatureItem(
        party: json['party'] as String? ?? '',
        signedAt:
            DateTime.tryParse(json['signed_at'] as String? ?? '')?.toUtc() ??
            DateTime.now().toUtc(),
      );
}

class AgreementDeliverableItem {
  const AgreementDeliverableItem({
    required this.id,
    required this.type,
    required this.quantity,
    required this.owedBy,
    required this.status,
    required this.version,
    this.externalUrl,
    this.revisionNote,
  });

  final String id;
  final String type;
  final int quantity;
  final String owedBy;
  final String status;
  final int version;
  final String? externalUrl;
  final String? revisionNote;

  factory AgreementDeliverableItem.fromJson(Map<dynamic, dynamic> json) =>
      AgreementDeliverableItem(
        id: json['id'] as String? ?? '',
        type: json['deliverable_type'] as String? ?? '',
        quantity: (json['quantity'] as num?)?.toInt() ?? 1,
        owedBy: json['owed_by'] as String? ?? 'BRAND',
        status: json['deliverable_status'] as String? ?? 'AWAITING_DELIVERY',
        version: (json['version'] as num?)?.toInt() ?? 1,
        externalUrl: json['external_url'] as String?,
        revisionNote: json['revision_note'] as String?,
      );
}

class AgreementDisputeItem {
  const AgreementDisputeItem({
    required this.id,
    required this.status,
    required this.reasonCode,
    this.affectsReviews = false,
  });

  final String id;
  final String status;
  final String reasonCode;
  final bool affectsReviews;

  factory AgreementDisputeItem.fromJson(Map<dynamic, dynamic> json) =>
      AgreementDisputeItem(
        id: json['id'] as String? ?? '',
        status: json['dispute_status'] as String? ?? 'OPEN',
        reasonCode: json['reason_code'] as String? ?? '',
        affectsReviews: json['affects_reviews'] == true,
      );
}

class AgreementDetailData {
  const AgreementDetailData({
    required this.id,
    required this.sessionId,
    required this.castingId,
    required this.brandId,
    required this.modelUserId,
    required this.status,
    required this.version,
    required this.isBrandView,
    this.canViewFinance = false,
    this.canSign = false,
    this.canViewContact = false,
    this.activeVersionId,
    this.confirmedVersionId,
    this.paymentStatus,
    this.paymentVersion = 1,
    this.fulfillmentStatus,
    this.reviewGateStatus,
    this.reviewBlindUntil,
    this.ownPhoneShared = false,
    this.versions = const [],
    this.signatures = const [],
    this.deliverables = const [],
    this.disputes = const [],
  });

  final String id;
  final String sessionId;
  final String castingId;
  final String brandId;
  final String modelUserId;
  final String status;
  final int version;
  final bool isBrandView;
  final bool canViewFinance;
  final bool canSign;
  final bool canViewContact;
  final String? activeVersionId;
  final String? confirmedVersionId;
  final String? paymentStatus;
  final int paymentVersion;
  final String? fulfillmentStatus;
  final String? reviewGateStatus;
  final DateTime? reviewBlindUntil;
  final bool ownPhoneShared;
  final List<AgreementVersionItem> versions;
  final List<AgreementSignatureItem> signatures;
  final List<AgreementDeliverableItem> deliverables;
  final List<AgreementDisputeItem> disputes;

  AgreementVersionItem? get activeVersion {
    if (versions.isEmpty) return null;
    for (final v in versions) {
      if (v.id == activeVersionId) return v;
    }
    return versions.first;
  }

  AgreementVersionItem? get previousVersion =>
      versions.length >= 2 ? versions[1] : null;

  bool get canConfirm =>
      status == 'READY_TO_CONFIRM' && canSign && activeVersionId != null;

  bool get hasOpenReviewDispute => disputes.any(
    (d) =>
        d.affectsReviews && (d.status == 'OPEN' || d.status == 'UNDER_REVIEW'),
  );
}

List<String> computeTermsDiff(
  CollaborationTermsDraft? prev,
  CollaborationTermsDraft? next,
) {
  if (prev == null || next == null) return const [];
  final diffs = <String>[];
  if (prev.compensationType != next.compensationType) {
    diffs.add(
      'نوع المقابل: ${prev.compensationType} ← ${next.compensationType}',
    );
  }
  if (prev.amount != next.amount) {
    diffs.add('المبلغ: ${prev.amount ?? 0} ← ${next.amount ?? 0}');
  }
  if (prev.startsAt != next.startsAt || prev.endsAt != next.endsAt) {
    diffs.add('تم تعديل توقيت الجلسة');
  }
  if (prev.deliverables.length != next.deliverables.length) {
    diffs.add(
      'عدد التسليمات: ${prev.deliverables.length} ← ${next.deliverables.length}',
    );
  }
  for (final scope in const [
    'PORTFOLIO',
    'SOCIAL_MEDIA',
    'PAID_ADVERTISING',
    'OTHER_COMMERCIAL',
  ]) {
    final before = prev.rights
        .where((r) => r.scope == scope)
        .any((r) => r.allowed);
    final after = next.rights
        .where((r) => r.scope == scope)
        .any((r) => r.allowed);
    if (before != after) {
      diffs.add(
        'حق $scope: ${before ? 'مسموح' : 'مغلق'} ← ${after ? 'مسموح' : 'مغلق'}',
      );
    }
  }
  return diffs;
}

class BusinessSessionSummary {
  const BusinessSessionSummary({
    required this.sessionId,
    required this.castingId,
    required this.title,
    required this.status,
    required this.startsAt,
    required this.endsAt,
    required this.occupiedSeats,
    required this.modelSlots,
    this.sessionVersion = 1,
  });

  final String sessionId;
  final String castingId;
  final String title;
  final String status;
  final DateTime startsAt;
  final DateTime endsAt;
  final int occupiedSeats;
  final int modelSlots;
  final int sessionVersion;
}

class SessionAgreementCardItem {
  const SessionAgreementCardItem({
    required this.agreementId,
    required this.status,
    required this.version,
    this.paymentStatus,
    this.isDisputedConfirmed = false,
  });

  final String agreementId;
  final String status;
  final int version;
  final String? paymentStatus;
  final bool isDisputedConfirmed;
}

class BusinessSessionDetailData {
  const BusinessSessionDetailData({
    required this.summary,
    required this.agreements,
    this.canSign = false,
    this.canViewFinance = false,
    this.canViewContact = false,
  });

  final BusinessSessionSummary summary;
  final List<SessionAgreementCardItem> agreements;
  final bool canSign;
  final bool canViewFinance;
  final bool canViewContact;
}
