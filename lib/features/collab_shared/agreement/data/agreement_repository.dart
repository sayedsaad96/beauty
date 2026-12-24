import 'dart:convert';

import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:beauty/features/collab_shared/agreement/domain/agreement_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract interface class AgreementRepository {
  Future<List<BusinessSessionSummary>> fetchBrandSessions(String brandId);

  Future<BusinessSessionDetailData> fetchBrandSessionDetail({
    required String brandId,
    required String sessionId,
  });

  Future<AgreementDetailData> fetchAgreementDetail({
    required String agreementId,
    required bool isBrandView,
  });

  Future<Result<String, CommandError>> approveTerms({
    required String agreementId,
    required int expectedVersion,
    required String agreementVersionId,
    required String intentId,
  });

  Future<Result<String, CommandError>> confirmAgreement({
    required String agreementId,
    required int expectedVersion,
    required String agreementVersionId,
    required String intentId,
  });

  Future<Result<String, CommandError>> cancelAgreement({
    required String agreementId,
    required int expectedVersion,
    required String reasonCode,
    required String reasonText,
    required String intentId,
  });

  Future<Result<String, CommandError>> cancelSession({
    required String sessionId,
    required int expectedVersion,
    required String reasonCode,
    required String reasonText,
    required String intentId,
  });

  Future<Result<String, CommandError>> completeSession({
    required String sessionId,
    required int expectedVersion,
    required String intentId,
  });

  Future<Result<String, CommandError>> paymentEvent({
    required String agreementId,
    required int expectedVersion,
    required String event,
    String? reasonText,
    required String intentId,
  });

  Future<Result<String, CommandError>> submitDeliverable({
    required String agreementId,
    required int expectedVersion,
    required String deliverableId,
    required String url,
    required String intentId,
  });

  Future<Result<String, CommandError>> acknowledgeDeliverable({
    required String agreementId,
    required int expectedVersion,
    required String deliverableId,
    required String decision,
    String? revisionNote,
    required String intentId,
  });

  Future<Result<String, CommandError>> openDispute({
    required String agreementId,
    required int expectedVersion,
    required String reasonCode,
    required String reasonText,
    required bool affectsReviews,
    required bool affectsCapacity,
    required String intentId,
  });

  Future<Result<String, CommandError>> setPhoneShare({
    required String agreementId,
    required int expectedVersion,
    required bool grant,
    required String intentId,
  });

  Future<Result<String, CommandError>> revealContact({
    required String agreementId,
    required int expectedVersion,
    required String intentId,
  });

  Future<Result<String, CommandError>> submitCollaborationReview({
    required String agreementId,
    required int expectedVersion,
    required int rating,
    String? comment,
    required String intentId,
  });
}

final agreementRepositoryProvider = Provider<AgreementRepository>(
  (ref) => SupabaseAgreementRepository(ref.watch(supabaseClientProvider), ref),
);

final class SupabaseAgreementRepository implements AgreementRepository {
  SupabaseAgreementRepository(this._client, this._ref);

  final SupabaseClient _client;
  final Ref _ref;

  Future<Set<String>> _brandPerms(String brandId) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return const {};
    final rows = await _client
        .from('brand_memberships')
        .select('id,member_role')
        .eq('brand_id', brandId)
        .eq('user_id', userId)
        .eq('status', 'ACTIVE')
        .limit(1);
    if (rows.isEmpty) return const {};
    if (rows.first['member_role'] == 'OWNER') {
      return const {
        'SIGN_COLLABORATION',
        'COLLAB_FINANCE_ACK',
        'COLLAB_CONTACT_VIEW',
      };
    }
    final perms = await _client
        .from('branch_permissions')
        .select('permission')
        .eq('membership_id', rows.first['id'] as String);
    return perms
        .map((r) => r['permission'] as String?)
        .whereType<String>()
        .toSet();
  }

  @override
  Future<List<BusinessSessionSummary>> fetchBrandSessions(
    String brandId,
  ) async {
    final rows = await _client
        .from('v_brand_castings')
        .select(
          'id,session_id,title,session_status,starts_at,ends_at,occupied_seats,model_slots',
        )
        .eq('brand_id', brandId)
        .not('session_id', 'is', null)
        .order('starts_at', ascending: false);
    return rows
        .map(
          (r) => BusinessSessionSummary(
            sessionId: r['session_id'] as String,
            castingId: r['id'] as String,
            title: r['title'] as String? ?? '',
            status: r['session_status'] as String? ?? 'SCHEDULED',
            startsAt:
                DateTime.tryParse(r['starts_at'] as String? ?? '')?.toUtc() ??
                DateTime.now().toUtc(),
            endsAt:
                DateTime.tryParse(r['ends_at'] as String? ?? '')?.toUtc() ??
                DateTime.now().toUtc(),
            occupiedSeats: (r['occupied_seats'] as num?)?.toInt() ?? 0,
            modelSlots: (r['model_slots'] as num?)?.toInt() ?? 1,
          ),
        )
        .toList(growable: false);
  }

  @override
  Future<BusinessSessionDetailData> fetchBrandSessionDetail({
    required String brandId,
    required String sessionId,
  }) async {
    final perms = await _brandPerms(brandId);
    final casting = await _client
        .from('v_brand_castings')
        .select(
          'id,session_id,title,session_status,starts_at,ends_at,occupied_seats,model_slots',
        )
        .eq('brand_id', brandId)
        .eq('session_id', sessionId)
        .single();
    final agRows = await _client
        .from('v_brand_session_agreements')
        .select('id,agreement_status,version,confirmed_at')
        .eq('session_id', sessionId);
    return BusinessSessionDetailData(
      summary: BusinessSessionSummary(
        sessionId: sessionId,
        castingId: casting['id'] as String,
        title: casting['title'] as String? ?? '',
        status: casting['session_status'] as String? ?? 'SCHEDULED',
        startsAt:
            DateTime.tryParse(casting['starts_at'] as String? ?? '')?.toUtc() ??
            DateTime.now().toUtc(),
        endsAt:
            DateTime.tryParse(casting['ends_at'] as String? ?? '')?.toUtc() ??
            DateTime.now().toUtc(),
        occupiedSeats: (casting['occupied_seats'] as num?)?.toInt() ?? 0,
        modelSlots: (casting['model_slots'] as num?)?.toInt() ?? 1,
      ),
      agreements: agRows
          .map(
            (r) => SessionAgreementCardItem(
              agreementId: r['id'] as String,
              status: r['agreement_status'] as String? ?? 'DRAFT',
              version: (r['version'] as num?)?.toInt() ?? 1,
              isDisputedConfirmed:
                  r['agreement_status'] == 'DISPUTED' &&
                  r['confirmed_at'] != null,
            ),
          )
          .toList(growable: false),
      canSign: perms.contains('SIGN_COLLABORATION'),
      canViewFinance: perms.contains('COLLAB_FINANCE_ACK'),
      canViewContact: perms.contains('COLLAB_CONTACT_VIEW'),
    );
  }

  @override
  Future<AgreementDetailData> fetchAgreementDetail({
    required String agreementId,
    required bool isBrandView,
  }) async {
    final table = isBrandView
        ? 'v_brand_session_agreements'
        : 'v_model_agreements';
    final ag = await _client
        .from(table)
        .select('*')
        .eq('id', agreementId)
        .single();
    final brandId = ag['brand_id'] as String? ?? '';
    final perms = isBrandView ? await _brandPerms(brandId) : const <String>{};
    final canViewFinance = !isBrandView || perms.contains('COLLAB_FINANCE_ACK');
    final canSign = !isBrandView || perms.contains('SIGN_COLLABORATION');
    final canViewContact =
        !isBrandView || perms.contains('COLLAB_CONTACT_VIEW');

    final versionRows = await _client
        .from('v_agreement_versions')
        .select('id,version_no,terms,created_at')
        .eq('agreement_id', agreementId)
        .order('version_no', ascending: false);
    final versions = versionRows
        .map((r) => AgreementVersionItem.fromJson(r))
        .toList(growable: false);
    final activeVerId = ag['active_version_id'] as String?;
    final sigRows = activeVerId == null
        ? const <dynamic>[]
        : await _client
              .from('v_agreement_signatures')
              .select('party,signed_at')
              .eq('agreement_version_id', activeVerId);
    final delivRows = await _client
        .from('v_collaboration_deliverables')
        .select('*')
        .eq('agreement_id', agreementId);
    final disputeRows = await _client
        .from('v_agreement_disputes')
        .select('id,dispute_status,reason_code,affects_reviews')
        .eq('agreement_id', agreementId);

    String? paymentStatus;
    var paymentVersion = 1;
    if (canViewFinance) {
      try {
        final payRows = await _client
            .from('v_agreement_payment_summaries')
            .select('payment_status,version')
            .eq('agreement_id', agreementId)
            .limit(1);
        if (payRows.isNotEmpty) {
          paymentStatus = payRows.first['payment_status'] as String?;
          paymentVersion = (payRows.first['version'] as num?)?.toInt() ?? 1;
        }
      } catch (_) {
        paymentStatus = null;
      }
    }

    String? reviewGateStatus;
    DateTime? blindUntil;
    try {
      final gateRows = await _client
          .from('v_collaboration_review_gates')
          .select('gate_status,blind_until')
          .eq('agreement_id', agreementId)
          .limit(1);
      if (gateRows.isNotEmpty) {
        reviewGateStatus = gateRows.first['gate_status'] as String?;
        blindUntil = DateTime.tryParse(
          gateRows.first['blind_until'] as String? ?? '',
        );
      }
    } catch (_) {
      reviewGateStatus = null;
    }

    var ownPhoneShared = false;
    try {
      final userId = _client.auth.currentUser?.id;
      final consentRows = await _client
          .from('v_phone_share_consents')
          .select('party_user_id,revoked_at')
          .eq('agreement_id', agreementId);
      ownPhoneShared = consentRows.any(
        (c) => c['party_user_id'] == userId && c['revoked_at'] == null,
      );
    } catch (_) {
      ownPhoneShared = false;
    }

    return AgreementDetailData(
      id: agreementId,
      sessionId: ag['session_id'] as String? ?? '',
      castingId: ag['casting_id'] as String? ?? '',
      brandId: brandId,
      modelUserId: ag['model_user_id'] as String? ?? '',
      status: ag['agreement_status'] as String? ?? 'DRAFT',
      version: (ag['version'] as num?)?.toInt() ?? 1,
      isBrandView: isBrandView,
      canViewFinance: canViewFinance,
      canSign: canSign,
      canViewContact: canViewContact,
      activeVersionId: activeVerId,
      confirmedVersionId: ag['confirmed_version_id'] as String?,
      paymentStatus: paymentStatus,
      paymentVersion: paymentVersion,
      reviewGateStatus: reviewGateStatus,
      reviewBlindUntil: blindUntil,
      ownPhoneShared: ownPhoneShared,
      versions: versions,
      signatures: sigRows
          .whereType<Map<dynamic, dynamic>>()
          .map(AgreementSignatureItem.fromJson)
          .toList(growable: false),
      deliverables: delivRows
          .map((r) => AgreementDeliverableItem.fromJson(r))
          .toList(growable: false),
      disputes: disputeRows
          .map((r) => AgreementDisputeItem.fromJson(r))
          .toList(growable: false),
    );
  }

  Future<Result<String, CommandError>> _send(
    String command,
    Map<String, dynamic> payload, {
    required String aggregateId,
    required int expectedVersion,
    required String intentId,
  }) async {
    final res = await _ref
        .read(commandClientProvider)
        .send(
          command,
          payload,
          aggregateId: aggregateId,
          expectedVersion: expectedVersion,
          intentId: intentId,
        );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.nextAction ?? res.value!.state);
  }

  @override
  Future<Result<String, CommandError>> approveTerms({
    required String agreementId,
    required int expectedVersion,
    required String agreementVersionId,
    required String intentId,
  }) => _send(
    'collaboration.approveTerms',
    {'agreement_version_id': agreementVersionId},
    aggregateId: agreementId,
    expectedVersion: expectedVersion,
    intentId: intentId,
  );

  @override
  Future<Result<String, CommandError>> confirmAgreement({
    required String agreementId,
    required int expectedVersion,
    required String agreementVersionId,
    required String intentId,
  }) => _send(
    'collaboration.confirmAgreement',
    {'agreement_version_id': agreementVersionId},
    aggregateId: agreementId,
    expectedVersion: expectedVersion,
    intentId: intentId,
  );

  @override
  Future<Result<String, CommandError>> cancelAgreement({
    required String agreementId,
    required int expectedVersion,
    required String reasonCode,
    required String reasonText,
    required String intentId,
  }) => _send(
    'collaboration.cancelAgreement',
    {'reason_code': reasonCode, 'reason_text': reasonText.trim()},
    aggregateId: agreementId,
    expectedVersion: expectedVersion,
    intentId: intentId,
  );

  @override
  Future<Result<String, CommandError>> cancelSession({
    required String sessionId,
    required int expectedVersion,
    required String reasonCode,
    required String reasonText,
    required String intentId,
  }) => _send(
    'collaboration.cancelSession',
    {'reason_code': reasonCode, 'reason_text': reasonText.trim()},
    aggregateId: sessionId,
    expectedVersion: expectedVersion,
    intentId: intentId,
  );

  @override
  Future<Result<String, CommandError>> completeSession({
    required String sessionId,
    required int expectedVersion,
    required String intentId,
  }) => _send(
    'collaboration.completeSession',
    const {},
    aggregateId: sessionId,
    expectedVersion: expectedVersion,
    intentId: intentId,
  );

  @override
  Future<Result<String, CommandError>> paymentEvent({
    required String agreementId,
    required int expectedVersion,
    required String event,
    String? reasonText,
    required String intentId,
  }) => _send(
    'collaboration.paymentEvent',
    {
      'event': event,
      if (reasonText != null && reasonText.trim().isNotEmpty)
        'reason_text': reasonText.trim(),
    },
    aggregateId: agreementId,
    expectedVersion: expectedVersion,
    intentId: intentId,
  );

  @override
  Future<Result<String, CommandError>> submitDeliverable({
    required String agreementId,
    required int expectedVersion,
    required String deliverableId,
    required String url,
    required String intentId,
  }) => _send(
    'collaboration.submitDeliverable',
    {'deliverable_id': deliverableId, 'url': url.trim()},
    aggregateId: agreementId,
    expectedVersion: expectedVersion,
    intentId: intentId,
  );

  @override
  Future<Result<String, CommandError>> acknowledgeDeliverable({
    required String agreementId,
    required int expectedVersion,
    required String deliverableId,
    required String decision,
    String? revisionNote,
    required String intentId,
  }) => _send(
    'collaboration.acknowledgeDeliverable',
    {
      'deliverable_id': deliverableId,
      'decision': decision,
      if (revisionNote != null && revisionNote.trim().isNotEmpty)
        'revision_note': revisionNote.trim(),
    },
    aggregateId: agreementId,
    expectedVersion: expectedVersion,
    intentId: intentId,
  );

  @override
  Future<Result<String, CommandError>> openDispute({
    required String agreementId,
    required int expectedVersion,
    required String reasonCode,
    required String reasonText,
    required bool affectsReviews,
    required bool affectsCapacity,
    required String intentId,
  }) => _send(
    'collaboration.openDispute',
    {
      'reason_code': reasonCode,
      'reason_text': reasonText.trim(),
      'affects_reviews': affectsReviews,
      'affects_capacity': affectsCapacity,
    },
    aggregateId: agreementId,
    expectedVersion: expectedVersion,
    intentId: intentId,
  );

  @override
  Future<Result<String, CommandError>> setPhoneShare({
    required String agreementId,
    required int expectedVersion,
    required bool grant,
    required String intentId,
  }) => _send(
    grant ? 'collab.grantPhoneShare' : 'collab.revokePhoneShare',
    const {},
    aggregateId: agreementId,
    expectedVersion: expectedVersion,
    intentId: intentId,
  );

  @override
  Future<Result<String, CommandError>> revealContact({
    required String agreementId,
    required int expectedVersion,
    required String intentId,
  }) async {
    final res = await _send(
      'collab.revealContact',
      const {},
      aggregateId: agreementId,
      expectedVersion: expectedVersion,
      intentId: intentId,
    );
    if (!res.isSuccess) return res;
    try {
      final decoded = jsonDecode(res.value!);
      if (decoded is Map<dynamic, dynamic>) {
        final phone =
            decoded['phone_e164'] as String? ?? decoded['phone'] as String?;
        if (phone != null) return Result.success(phone);
      }
    } catch (_) {
      // Return raw response when not JSON.
    }
    return res;
  }

  @override
  Future<Result<String, CommandError>> submitCollaborationReview({
    required String agreementId,
    required int expectedVersion,
    required int rating,
    String? comment,
    required String intentId,
  }) => _send(
    'review.submitCollaboration',
    {
      'rating': rating,
      if (comment != null && comment.trim().isNotEmpty)
        'comment': comment.trim(),
    },
    aggregateId: agreementId,
    expectedVersion: expectedVersion,
    intentId: intentId,
  );
}
