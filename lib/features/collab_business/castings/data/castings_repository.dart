import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:beauty/features/collab_business/castings/domain/casting_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract interface class CastingsRepository {
  Future<List<BrandCastingItem>> fetchBrandCastings(String brandId);

  Future<CastingEditorLookups> fetchEditorLookups(String brandId);

  Future<Result<String, CommandError>> saveOrPublish({
    required CastingDraftPayload payload,
    String? castingId,
    int? expectedVersion,
    required String intentId,
  });

  Future<Result<String, CommandError>> submitForReview({
    required String castingId,
    required int expectedVersion,
    required String intentId,
  });

  Future<Result<String, CommandError>> closeCasting({
    required String castingId,
    required int expectedVersion,
    required String intentId,
  });

  Future<Result<String, CommandError>> cancelCasting({
    required String castingId,
    required int expectedVersion,
    required String intentId,
  });
}

final castingsRepositoryProvider = Provider<CastingsRepository>(
  (ref) => SupabaseCastingsRepository(ref.watch(supabaseClientProvider), ref),
);

final class SupabaseCastingsRepository implements CastingsRepository {
  SupabaseCastingsRepository(this._client, this._ref);

  final SupabaseClient _client;
  final Ref _ref;

  @override
  Future<List<BrandCastingItem>> fetchBrandCastings(String brandId) async {
    final rows = await _client
        .from('v_brand_castings')
        .select('*')
        .eq('brand_id', brandId)
        .order('starts_at', ascending: false);
    return rows
        .map((r) => BrandCastingItem.fromJson(r))
        .toList(growable: false);
  }

  @override
  Future<CastingEditorLookups> fetchEditorLookups(String brandId) async {
    final branchRows = await _client
        .from('branches')
        .select('id,name')
        .eq('brand_id', brandId)
        .order('name');
    final branches = branchRows
        .map(
          (r) => CastingLookupOption(
            id: r['id'] as String,
            name: r['name'] as String? ?? '',
          ),
        )
        .toList(growable: false);
    final areaRows = await _client
        .from('v_public_areas')
        .select('id,name_ar')
        .order('name_ar');
    final areas = areaRows
        .map(
          (r) => CastingLookupOption(
            id: r['id'] as String,
            name: r['name_ar'] as String? ?? '',
          ),
        )
        .toList(growable: false);
    final branchIds = branches.map((b) => b.id).toList(growable: false);
    final resourceRows = branchIds.isEmpty
        ? const <dynamic>[]
        : await _client
              .from('resources')
              .select('id,name')
              .inFilter('branch_id', branchIds);
    final resources = resourceRows
        .whereType<Map<dynamic, dynamic>>()
        .map(
          (r) => CastingLookupOption(
            id: r['id'] as String,
            name: r['name'] as String? ?? '',
          ),
        )
        .toList(growable: false);
    return CastingEditorLookups(
      branches: branches,
      areas: areas,
      resources: resources,
    );
  }

  @override
  Future<Result<String, CommandError>> saveOrPublish({
    required CastingDraftPayload payload,
    String? castingId,
    int? expectedVersion,
    required String intentId,
  }) async {
    final res = await _ref
        .read(commandClientProvider)
        .send(
          'casting.publish',
          payload.toJson(),
          aggregateId: castingId,
          expectedVersion: expectedVersion,
          intentId: intentId,
        );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.state);
  }

  @override
  Future<Result<String, CommandError>> submitForReview({
    required String castingId,
    required int expectedVersion,
    required String intentId,
  }) async {
    final res = await _ref
        .read(commandClientProvider)
        .send(
          'casting.submitForReview',
          const {},
          aggregateId: castingId,
          expectedVersion: expectedVersion,
          intentId: intentId,
        );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.state);
  }

  @override
  Future<Result<String, CommandError>> closeCasting({
    required String castingId,
    required int expectedVersion,
    required String intentId,
  }) async {
    final res = await _ref
        .read(commandClientProvider)
        .send(
          'casting.close',
          const {},
          aggregateId: castingId,
          expectedVersion: expectedVersion,
          intentId: intentId,
        );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.state);
  }

  @override
  Future<Result<String, CommandError>> cancelCasting({
    required String castingId,
    required int expectedVersion,
    required String intentId,
  }) async {
    final res = await _ref
        .read(commandClientProvider)
        .send(
          'casting.cancel',
          const {},
          aggregateId: castingId,
          expectedVersion: expectedVersion,
          intentId: intentId,
        );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.state);
  }
}
