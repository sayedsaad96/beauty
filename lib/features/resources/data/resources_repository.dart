import 'dart:convert';

import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:beauty/features/resources/domain/resource_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract interface class ResourcesRepository {
  Future<ResourcesOverview> fetchResources(String brandId);

  Future<Result<String, CommandError>> upsertResource({
    required String brandId,
    required String branchId,
    String? resourceId,
    required String name,
    required String resourceType,
    required int capacityUnits,
    required bool isActive,
    required String intentId,
  });

  Future<Result<String, CommandError>> upsertTimeBlock({
    required String brandId,
    required String branchId,
    String? resourceId,
    required DateTime startAt,
    required DateTime endAt,
    required String reasonCode,
    String? note,
    required String intentId,
  });

  Future<Result<int, CommandError>> removeTimeBlock({
    required String brandId,
    required String branchId,
    required String timeBlockId,
    required String intentId,
  });
}

List<String> parseResourceConflicts(CommandError error) {
  final raw = error.nextAction;
  if (raw == null || raw.isEmpty) return const [];
  try {
    final decoded = jsonDecode(raw);
    if (decoded is Map && decoded['conflicts'] is List) {
      return (decoded['conflicts'] as List).map((e) => e.toString()).toList();
    }
  } catch (_) {
    // Fallback below.
  }
  return [raw];
}

final resourcesRepositoryProvider = Provider<ResourcesRepository>(
  (ref) => SupabaseResourcesRepository(ref.watch(supabaseClientProvider), ref),
);

final class SupabaseResourcesRepository implements ResourcesRepository {
  SupabaseResourcesRepository(this._client, this._ref);
  final SupabaseClient _client;
  final Ref _ref;

  @override
  Future<ResourcesOverview> fetchResources(String brandId) async {
    final branchRows = await _client
        .from('branches')
        .select('id,name')
        .eq('brand_id', brandId);
    final branches = {
      for (final r in branchRows as List)
        r['id'] as String: r['name'] as String,
    };
    final branchIds = branches.keys.toList();
    final resRows = branchIds.isEmpty
        ? <dynamic>[]
        : await _client
              .from('resources')
              .select(
                'id,branch_id,name,resource_type,capacity_units,is_active',
              )
              .inFilter('branch_id', branchIds);
    final blockRows = branchIds.isEmpty
        ? <dynamic>[]
        : await _client
              .from('time_blocks')
              .select(
                'id,branch_id,resource_id,start_at,end_at,reason_code,note',
              )
              .inFilter('branch_id', branchIds);

    return ResourcesOverview(
      brandId: brandId,
      branches: branches,
      resources: resRows
          .map(
            (r) => ResourceItem(
              id: r['id'] as String,
              branchId: r['branch_id'] as String,
              name: r['name'] as String,
              resourceType: r['resource_type'] as String? ?? 'CHAIR',
              capacityUnits: (r['capacity_units'] as num?)?.toInt() ?? 1,
              isActive: r['is_active'] == true,
            ),
          )
          .toList(),
      timeBlocks: blockRows
          .map(
            (r) => TimeBlockItem(
              id: r['id'] as String,
              branchId: r['branch_id'] as String,
              resourceId: r['resource_id'] as String?,
              startAt: DateTime.parse(r['start_at'] as String),
              endAt: DateTime.parse(r['end_at'] as String),
              reasonCode: r['reason_code'] as String? ?? 'CLOSED',
              note: r['note'] as String?,
            ),
          )
          .toList(),
    );
  }

  @override
  Future<Result<String, CommandError>> upsertResource({
    required String brandId,
    required String branchId,
    String? resourceId,
    required String name,
    required String resourceType,
    required int capacityUnits,
    required bool isActive,
    required String intentId,
  }) async {
    final res = await _ref
        .read(commandClientProvider)
        .send(
          'resource.upsert',
          {
            'branch_id': branchId,
            'resource_id': ?resourceId,
            'name': name.trim(),
            'resource_type': resourceType,
            'capacity_units': capacityUnits,
            'is_active': isActive,
          },
          aggregateId: brandId,
          intentId: intentId,
        );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.entityId);
  }

  @override
  Future<Result<String, CommandError>> upsertTimeBlock({
    required String brandId,
    required String branchId,
    String? resourceId,
    required DateTime startAt,
    required DateTime endAt,
    required String reasonCode,
    String? note,
    required String intentId,
  }) async {
    final res = await _ref
        .read(commandClientProvider)
        .send(
          'timeBlock.upsert',
          {
            'branch_id': branchId,
            'resource_id': ?resourceId,
            'start_at': startAt.toUtc().toIso8601String(),
            'end_at': endAt.toUtc().toIso8601String(),
            'reason_code': reasonCode,
            'note': note?.trim(),
          },
          aggregateId: brandId,
          intentId: intentId,
        );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.entityId);
  }

  @override
  Future<Result<int, CommandError>> removeTimeBlock({
    required String brandId,
    required String branchId,
    required String timeBlockId,
    required String intentId,
  }) async {
    final res = await _ref
        .read(commandClientProvider)
        .send(
          'timeBlock.remove',
          {'branch_id': branchId, 'time_block_id': timeBlockId},
          aggregateId: brandId,
          intentId: intentId,
        );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.version);
  }
}
