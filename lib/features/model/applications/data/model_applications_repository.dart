import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:beauty/features/collab_shared/terms_editor/domain/terms_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ModelApplicationItem {
  const ModelApplicationItem({
    required this.id,
    required this.castingId,
    required this.origin,
    required this.status,
    required this.version,
    this.note,
    this.agreementId,
    this.agreementVersion = 1,
    this.activeVersionId,
    this.terms,
    this.previousTerms,
  });

  final String id;
  final String castingId;
  final String origin;
  final String status;
  final int version;
  final String? note;
  final String? agreementId;
  final int agreementVersion;
  final String? activeVersionId;
  final CollaborationTermsDraft? terms;
  final CollaborationTermsDraft? previousTerms;

  bool get isApplied => origin == 'APPLIED';
  bool get isInvited => origin == 'INVITED';
  bool get hasSentOffer => agreementId != null && activeVersionId != null;
  bool get canWithdrawOrDecline =>
      status == 'SUBMITTED' ||
      status == 'SHORTLISTED' ||
      status == 'OFFERED' ||
      status == 'COUNTER_PROPOSED';

  factory ModelApplicationItem.fromJson(
    Map<dynamic, dynamic> json, {
    String? agreementId,
    int agreementVersion = 1,
    String? activeVersionId,
    CollaborationTermsDraft? terms,
    CollaborationTermsDraft? previousTerms,
  }) => ModelApplicationItem(
    id: json['id'] as String? ?? '',
    castingId: json['casting_id'] as String? ?? '',
    origin: json['origin'] as String? ?? 'APPLIED',
    status: json['application_status'] as String? ?? 'SUBMITTED',
    version: (json['version'] as num?)?.toInt() ?? 1,
    note: json['note'] as String?,
    agreementId: agreementId,
    agreementVersion: agreementVersion,
    activeVersionId: activeVersionId,
    terms: terms,
    previousTerms: previousTerms,
  );
}

abstract interface class ModelApplicationsRepository {
  Future<List<ModelApplicationItem>> fetchMyApplications();

  Future<Result<String, CommandError>> respond({
    required String applicationId,
    required int expectedVersion,
    required String action,
    required String intentId,
  });

  Future<Result<String, CommandError>> approveOffer({
    required String agreementId,
    required int expectedVersion,
    required String agreementVersionId,
    required String intentId,
  });

  Future<Result<String, CommandError>> counterOffer({
    required String agreementId,
    required int expectedVersion,
    required CollaborationTermsDraft terms,
    required String intentId,
  });
}

final modelApplicationsRepositoryProvider =
    Provider<ModelApplicationsRepository>(
      (ref) => SupabaseModelApplicationsRepository(
        ref.watch(supabaseClientProvider),
        ref,
      ),
    );

final class SupabaseModelApplicationsRepository
    implements ModelApplicationsRepository {
  SupabaseModelApplicationsRepository(this._client, this._ref);

  final SupabaseClient _client;
  final Ref _ref;

  @override
  Future<List<ModelApplicationItem>> fetchMyApplications() async {
    final rows = await _client
        .from('v_model_casting_applications')
        .select('*')
        .order('created_at', ascending: false);

    final agreementsByApp = <String, Map<dynamic, dynamic>>{};
    final versionsByAg = <String, List<Map<dynamic, dynamic>>>{};
    try {
      final agreements = await _client
          .from('v_model_agreements')
          .select('id,application_id,version,active_version_id');
      for (final ag in agreements) {
        final appId = ag['application_id'] as String?;
        if (appId != null) agreementsByApp[appId] = ag;
      }
      final agIds = agreements
          .map((a) => a['id'] as String?)
          .whereType<String>()
          .toList(growable: false);
      if (agIds.isNotEmpty) {
        final vRows = await _client
            .from('v_agreement_versions')
            .select('agreement_id,version_no,terms')
            .inFilter('agreement_id', agIds)
            .order('version_no', ascending: false);
        for (final v in vRows) {
          final aid = v['agreement_id'] as String?;
          if (aid != null) {
            (versionsByAg[aid] ??= []).add(v);
          }
        }
      }
    } catch (_) {
      // Optional enrichment.
    }

    return rows
        .map((r) {
          final appId = r['id'] as String?;
          final ag = appId == null ? null : agreementsByApp[appId];
          final agId = ag?['id'] as String?;
          final vList = agId == null ? null : versionsByAg[agId];
          CollaborationTermsDraft? currentTerms;
          CollaborationTermsDraft? prevTerms;
          if (vList != null && vList.isNotEmpty) {
            final t0 = vList[0]['terms'];
            if (t0 is Map<dynamic, dynamic>) {
              currentTerms = CollaborationTermsDraft.fromJson(t0);
            }
            if (vList.length >= 2) {
              final t1 = vList[1]['terms'];
              if (t1 is Map<dynamic, dynamic>) {
                prevTerms = CollaborationTermsDraft.fromJson(t1);
              }
            }
          }
          return ModelApplicationItem.fromJson(
            r,
            agreementId: agId,
            agreementVersion: (ag?['version'] as num?)?.toInt() ?? 1,
            activeVersionId: ag?['active_version_id'] as String?,
            terms: currentTerms,
            previousTerms: prevTerms,
          );
        })
        .toList(growable: false);
  }

  @override
  Future<Result<String, CommandError>> respond({
    required String applicationId,
    required int expectedVersion,
    required String action,
    required String intentId,
  }) async {
    final res = await _ref
        .read(commandClientProvider)
        .send(
          'casting.respondToApplication',
          {'action': action},
          aggregateId: applicationId,
          expectedVersion: expectedVersion,
          intentId: intentId,
        );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.state);
  }

  @override
  Future<Result<String, CommandError>> approveOffer({
    required String agreementId,
    required int expectedVersion,
    required String agreementVersionId,
    required String intentId,
  }) async {
    final res = await _ref
        .read(commandClientProvider)
        .send(
          'collaboration.approveTerms',
          {'agreement_version_id': agreementVersionId},
          aggregateId: agreementId,
          expectedVersion: expectedVersion,
          intentId: intentId,
        );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.state);
  }

  @override
  Future<Result<String, CommandError>> counterOffer({
    required String agreementId,
    required int expectedVersion,
    required CollaborationTermsDraft terms,
    required String intentId,
  }) async {
    final res = await _ref
        .read(commandClientProvider)
        .send(
          'collaboration.offerOrCounter',
          {'terms': terms.toJson()},
          aggregateId: agreementId,
          expectedVersion: expectedVersion,
          intentId: intentId,
        );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.state);
  }
}
