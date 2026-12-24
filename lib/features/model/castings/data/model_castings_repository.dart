import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:beauty/features/model/castings/domain/model_casting_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract interface class ModelCastingsRepository {
  Future<List<ModelCastingItem>> fetchOpportunities({
    String? areaId,
    String? workType,
    String? compensationType,
  });

  Future<ModelCastingItem?> fetchCastingDetail(String castingId);

  Future<Result<String, CommandError>> apply({
    required String castingId,
    String? note,
    required String intentId,
  });
}

final modelCastingsRepositoryProvider = Provider<ModelCastingsRepository>(
  (ref) =>
      SupabaseModelCastingsRepository(ref.watch(supabaseClientProvider), ref),
);

final class SupabaseModelCastingsRepository implements ModelCastingsRepository {
  SupabaseModelCastingsRepository(this._client, this._ref);

  final SupabaseClient _client;
  final Ref _ref;

  @override
  Future<List<ModelCastingItem>> fetchOpportunities({
    String? areaId,
    String? workType,
    String? compensationType,
  }) async {
    var query = _client.from('v_model_castings').select('*');
    if (areaId != null && areaId.isNotEmpty) {
      query = query.eq('area_id', areaId);
    }
    if (compensationType != null && compensationType.isNotEmpty) {
      query = query.eq('compensation_type', compensationType);
    }
    final rows = await query.order('starts_at');
    final appliedIds = <String>{};
    try {
      final apps = await _client
          .from('v_model_casting_applications')
          .select('casting_id');
      for (final a in apps) {
        final cid = a['casting_id'] as String?;
        if (cid != null) appliedIds.add(cid);
      }
    } catch (_) {
      // Optional enrichment.
    }
    final filtered = rows
        .map(
          (r) => ModelCastingItem.fromJson(
            r,
            alreadyApplied: appliedIds.contains(r['id'] as String?),
          ),
        )
        .where((item) {
          if (workType == null || workType.trim().isEmpty) return true;
          return item.workType.toLowerCase().contains(
            workType.trim().toLowerCase(),
          );
        })
        .toList(growable: false);
    return filtered;
  }

  @override
  Future<ModelCastingItem?> fetchCastingDetail(String castingId) async {
    final rows = await _client
        .from('v_model_castings')
        .select('*')
        .eq('id', castingId)
        .limit(1);
    if (rows.isEmpty) return null;
    var applied = false;
    try {
      final apps = await _client
          .from('v_model_casting_applications')
          .select('id')
          .eq('casting_id', castingId)
          .limit(1);
      applied = apps.isNotEmpty;
    } catch (_) {
      applied = false;
    }
    return ModelCastingItem.fromJson(rows.first, alreadyApplied: applied);
  }

  @override
  Future<Result<String, CommandError>> apply({
    required String castingId,
    String? note,
    required String intentId,
  }) async {
    final trimmed = note?.trim();
    final res = await _ref.read(commandClientProvider).send('casting.apply', {
      'casting_id': castingId,
      if (trimmed != null && trimmed.isNotEmpty) 'note': trimmed,
    }, intentId: intentId);
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.entityId);
  }
}
