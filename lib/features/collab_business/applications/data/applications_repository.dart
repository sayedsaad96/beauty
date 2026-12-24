import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:beauty/features/collab_shared/terms_editor/domain/terms_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class BrandCastingApplicationItem {
  const BrandCastingApplicationItem({
    required this.id,
    required this.castingId,
    required this.modelUserId,
    required this.origin,
    required this.status,
    required this.version,
    this.note,
    this.agreementId,
    this.agreementVersion = 1,
    this.counterpartySigned = false,
  });

  final String id;
  final String castingId;
  final String modelUserId;
  final String origin;
  final String status;
  final int version;
  final String? note;
  final String? agreementId;
  final int agreementVersion;
  final bool counterpartySigned;

  bool get canRespond =>
      status == 'SUBMITTED' ||
      status == 'SHORTLISTED' ||
      status == 'COUNTER_PROPOSED';

  factory BrandCastingApplicationItem.fromJson(
    Map<dynamic, dynamic> json, {
    String? agreementId,
    int agreementVersion = 1,
    bool counterpartySigned = false,
  }) => BrandCastingApplicationItem(
    id: json['id'] as String? ?? '',
    castingId: json['casting_id'] as String? ?? '',
    modelUserId: json['model_user_id'] as String? ?? '',
    origin: json['origin'] as String? ?? 'APPLIED',
    status: json['application_status'] as String? ?? 'SUBMITTED',
    version: (json['version'] as num?)?.toInt() ?? 1,
    note: json['note'] as String?,
    agreementId: agreementId,
    agreementVersion: agreementVersion,
    counterpartySigned: counterpartySigned,
  );
}

abstract interface class BrandApplicationsRepository {
  Future<List<BrandCastingApplicationItem>> fetchApplications({
    required String brandId,
    String? castingId,
  });

  Future<Result<String, CommandError>> respond({
    required String applicationId,
    required int expectedVersion,
    required String action,
    required String intentId,
  });

  Future<Result<String, CommandError>> sendOffer({
    required String agreementId,
    required int expectedVersion,
    required CollaborationTermsDraft terms,
    required String intentId,
  });
}

final brandApplicationsRepositoryProvider =
    Provider<BrandApplicationsRepository>(
      (ref) => SupabaseBrandApplicationsRepository(
        ref.watch(supabaseClientProvider),
        ref,
      ),
    );

final class SupabaseBrandApplicationsRepository
    implements BrandApplicationsRepository {
  SupabaseBrandApplicationsRepository(this._client, this._ref);

  final SupabaseClient _client;
  final Ref _ref;

  @override
  Future<List<BrandCastingApplicationItem>> fetchApplications({
    required String brandId,
    String? castingId,
  }) async {
    final List<String> castingIds;
    if (castingId != null && castingId.isNotEmpty) {
      castingIds = [castingId];
    } else {
      final castings = await _client
          .from('v_brand_castings')
          .select('id')
          .eq('brand_id', brandId);
      castingIds = castings
          .map((r) => r['id'] as String?)
          .whereType<String>()
          .toList(growable: false);
    }
    if (castingIds.isEmpty) return const [];

    final rows = await _client
        .from('v_brand_casting_applications')
        .select('*')
        .inFilter('casting_id', castingIds)
        .order('created_at', ascending: false);

    final agreementByApp = <String, Map<dynamic, dynamic>>{};
    try {
      final agreements = await _client
          .from('v_brand_session_agreements')
          .select('id,application_id,version,agreement_status')
          .eq('brand_id', brandId);
      for (final a in agreements) {
        final appId = a['application_id'] as String?;
        if (appId != null) agreementByApp[appId] = a;
      }
    } catch (_) {
      // Optional enrichment.
    }

    return rows
        .map((r) {
          final appId = r['id'] as String?;
          final ag = appId == null ? null : agreementByApp[appId];
          return BrandCastingApplicationItem.fromJson(
            r,
            agreementId: ag?['id'] as String?,
            agreementVersion: (ag?['version'] as num?)?.toInt() ?? 1,
            counterpartySigned:
                ag?['agreement_status'] == 'AWAITING_APPROVALS' ||
                ag?['agreement_status'] == 'READY_TO_CONFIRM',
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
  Future<Result<String, CommandError>> sendOffer({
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
