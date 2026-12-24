import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:beauty/features/branches/domain/branch_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract interface class BranchesRepository {
  Future<BranchesOverview> fetchBranches(String brandId);

  Future<Result<String, CommandError>> upsertBranch({
    required String brandId,
    String? branchId,
    required String name,
    String? areaId,
    String? addressText,
    required bool isPrimary,
    required String status,
    required bool acceptsHomeService,
    required String intentId,
  });

  Future<Result<int, CommandError>> setHours({
    required String brandId,
    required String branchId,
    required List<WorkingInterval> intervals,
    required String intentId,
  });

  Future<Result<int, CommandError>> setCoverage({
    required String brandId,
    required String branchId,
    required List<CoverageZone> zones,
    required String intentId,
  });
}

final branchesRepositoryProvider = Provider<BranchesRepository>(
  (ref) => SupabaseBranchesRepository(ref.watch(supabaseClientProvider), ref),
);

final class SupabaseBranchesRepository implements BranchesRepository {
  SupabaseBranchesRepository(this._client, this._ref);
  final SupabaseClient _client;
  final Ref _ref;

  @override
  Future<BranchesOverview> fetchBranches(String brandId) async {
    final brandRow = await _client
        .from('brands')
        .select('brand_type')
        .eq('id', brandId)
        .single();
    final isCenter = brandRow['brand_type'] == 'BEAUTY_CENTER';
    final areaRows = await _client
        .from('v_public_areas')
        .select('id,name_ar')
        .eq('level', 'DISTRICT')
        .order('sort');
    final areas = {
      for (final row in areaRows as List)
        row['id'] as String: row['name_ar'] as String,
    };
    final branchRows = await _client
        .from('branches')
        .select(
          'id,brand_id,name,status,is_primary,accepts_home_service,area_id,address_text',
        )
        .eq('brand_id', brandId)
        .order('is_primary', ascending: false);
    final branches = (branchRows as List)
        .map(
          (r) => BranchModel(
            id: r['id'] as String,
            brandId: r['brand_id'] as String,
            name: r['name'] as String,
            status: r['status'] as String? ?? 'ACTIVE',
            isPrimary: r['is_primary'] == true,
            acceptsHomeService: r['accepts_home_service'] == true,
            areaId: r['area_id'] as String?,
            addressText: r['address_text'] as String?,
          ),
        )
        .toList();
    return BranchesOverview(
      brandId: brandId,
      isBeautyCenter: isCenter,
      branches: branches,
      areas: areas,
    );
  }

  @override
  Future<Result<String, CommandError>> upsertBranch({
    required String brandId,
    String? branchId,
    required String name,
    String? areaId,
    String? addressText,
    required bool isPrimary,
    required String status,
    required bool acceptsHomeService,
    required String intentId,
  }) async {
    final res = await _ref
        .read(commandClientProvider)
        .send(
          'branch.upsert',
          {
            'branch_id': ?branchId,
            'name': name.trim(),
            'area_id': ?areaId,
            if (addressText != null) 'address_text': addressText.trim(),
            'is_primary': isPrimary,
            'status': status,
            'accepts_home_service': acceptsHomeService,
          },
          aggregateId: brandId,
          intentId: intentId,
        );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.entityId);
  }

  @override
  Future<Result<int, CommandError>> setHours({
    required String brandId,
    required String branchId,
    required List<WorkingInterval> intervals,
    required String intentId,
  }) async {
    final res = await _ref
        .read(commandClientProvider)
        .send(
          'branch.setHours',
          {
            'branch_id': branchId,
            'intervals': intervals.map((i) => i.toJson()).toList(),
          },
          aggregateId: brandId,
          intentId: intentId,
        );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.version);
  }

  @override
  Future<Result<int, CommandError>> setCoverage({
    required String brandId,
    required String branchId,
    required List<CoverageZone> zones,
    required String intentId,
  }) async {
    final res = await _ref
        .read(commandClientProvider)
        .send(
          'branch.setCoverage',
          {
            'branch_id': branchId,
            'zones': zones.map((z) => z.toJson()).toList(),
          },
          aggregateId: brandId,
          intentId: intentId,
        );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.version);
  }
}
