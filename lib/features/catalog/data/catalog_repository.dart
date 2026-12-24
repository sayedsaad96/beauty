import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:beauty/features/catalog/domain/catalog_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract interface class CatalogRepository {
  Future<CatalogOverview> fetchCatalog(String brandId);

  Future<Result<String, CommandError>> upsertService({
    required String brandId,
    String? serviceId,
    required String categoryId,
    required String name,
    String? description,
    required bool isActive,
    required String intentId,
  });

  Future<Result<String, CommandError>> upsertBranchService({
    required String brandId,
    String? branchServiceId,
    required String branchId,
    required String serviceId,
    required double priceAmount,
    required int durationMin,
    required int prepBufferMin,
    required int cleanupBufferMin,
    required List<String> locationModes,
    required String depositMode,
    required double depositValue,
    required bool requiresApproval,
    required String holdPolicy,
    required int maxQuantity,
    required bool isActive,
    required String intentId,
  });

  Future<Result<int, CommandError>> setCapacityRule({
    required String brandId,
    required String branchId,
    required String branchServiceId,
    required String resourceType,
    required String intentId,
  });
}

final catalogRepositoryProvider = Provider<CatalogRepository>(
  (ref) => SupabaseCatalogRepository(ref.watch(supabaseClientProvider), ref),
);

final class SupabaseCatalogRepository implements CatalogRepository {
  SupabaseCatalogRepository(this._client, this._ref);
  final SupabaseClient _client;
  final Ref _ref;

  @override
  Future<CatalogOverview> fetchCatalog(String brandId) async {
    final catsRaw = await _client
        .from('v_public_categories')
        .select('id,name_ar')
        .order('sort');
    final categories = {
      for (final r in catsRaw as List)
        r['id'] as String: r['name_ar'] as String,
    };
    final branchesRaw = await _client
        .from('branches')
        .select('id,name')
        .eq('brand_id', brandId);
    final branches = {
      for (final r in branchesRaw as List)
        r['id'] as String: r['name'] as String,
    };
    final servicesRaw = await _client
        .from('services')
        .select('id,brand_id,category_id,name,description,is_active')
        .eq('brand_id', brandId);
    final bsRaw = await _client
        .from('branch_services')
        .select(
          'id,branch_id,service_id,price_amount,duration_min,prep_buffer_min,cleanup_buffer_min,location_modes,deposit_mode,deposit_value,requires_approval,hold_policy,max_quantity,is_active',
        )
        .inFilter('branch_id', branches.keys.toList());
    final byService = <String, List<BranchServiceConfig>>{};
    for (final raw in bsRaw as List) {
      final r = Map<String, dynamic>.from(raw as Map);
      final serviceId = r['service_id'] as String;
      final branchId = r['branch_id'] as String;
      final modes = r['location_modes'] is List
          ? (r['location_modes'] as List).whereType<String>().toList()
          : const ['IN_BRANCH'];
      byService
          .putIfAbsent(serviceId, () => [])
          .add(
            BranchServiceConfig(
              id: r['id'] as String,
              branchId: branchId,
              branchName: branches[branchId] ?? '',
              serviceId: serviceId,
              priceAmount: (r['price_amount'] as num?)?.toDouble() ?? 0,
              durationMin: (r['duration_min'] as num?)?.toInt() ?? 60,
              prepBufferMin: (r['prep_buffer_min'] as num?)?.toInt() ?? 0,
              cleanupBufferMin: (r['cleanup_buffer_min'] as num?)?.toInt() ?? 0,
              locationModes: modes,
              depositMode: r['deposit_mode'] as String? ?? 'NONE',
              depositValue: (r['deposit_value'] as num?)?.toDouble() ?? 0,
              requiresApproval: r['requires_approval'] == true,
              holdPolicy: r['hold_policy'] as String? ?? 'NONE',
              maxQuantity: (r['max_quantity'] as num?)?.toInt() ?? 1,
              isActive: r['is_active'] == true,
            ),
          );
    }

    final services = (servicesRaw as List).map((raw) {
      final r = Map<String, dynamic>.from(raw as Map);
      final id = r['id'] as String;
      final catId = r['category_id'] as String;
      return CatalogServiceItem(
        id: id,
        brandId: r['brand_id'] as String,
        categoryId: catId,
        categoryName: categories[catId] ?? '',
        name: r['name'] as String,
        description: r['description'] as String?,
        isActive: r['is_active'] == true,
        branchConfigs: byService[id] ?? const [],
      );
    }).toList();

    return CatalogOverview(
      brandId: brandId,
      services: services,
      categories: categories,
      branches: branches,
      canManageServices: true,
      canManagePricing: true,
    );
  }

  @override
  Future<Result<String, CommandError>> upsertService({
    required String brandId,
    String? serviceId,
    required String categoryId,
    required String name,
    String? description,
    required bool isActive,
    required String intentId,
  }) async {
    final res = await _ref
        .read(commandClientProvider)
        .send(
          'service.upsert',
          {
            'service_id': ?serviceId,
            'category_id': categoryId,
            'name': name.trim(),
            'description': description?.trim(),
            'is_active': isActive,
          },
          aggregateId: brandId,
          intentId: intentId,
        );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.entityId);
  }

  @override
  Future<Result<String, CommandError>> upsertBranchService({
    required String brandId,
    String? branchServiceId,
    required String branchId,
    required String serviceId,
    required double priceAmount,
    required int durationMin,
    required int prepBufferMin,
    required int cleanupBufferMin,
    required List<String> locationModes,
    required String depositMode,
    required double depositValue,
    required bool requiresApproval,
    required String holdPolicy,
    required int maxQuantity,
    required bool isActive,
    required String intentId,
  }) async {
    final res = await _ref
        .read(commandClientProvider)
        .send(
          'branchService.upsert',
          {
            'branch_service_id': ?branchServiceId,
            'branch_id': branchId,
            'service_id': serviceId,
            'price_amount': priceAmount,
            'duration_min': durationMin,
            'prep_buffer_min': prepBufferMin,
            'cleanup_buffer_min': cleanupBufferMin,
            'location_modes': locationModes,
            'deposit_mode': depositMode,
            'deposit_value': depositValue,
            'requires_approval': requiresApproval,
            'hold_policy': holdPolicy,
            'max_quantity': maxQuantity,
            'is_active': isActive,
          },
          aggregateId: brandId,
          intentId: intentId,
        );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.entityId);
  }

  @override
  Future<Result<int, CommandError>> setCapacityRule({
    required String brandId,
    required String branchId,
    required String branchServiceId,
    required String resourceType,
    required String intentId,
  }) async {
    final res = await _ref
        .read(commandClientProvider)
        .send(
          'resource.setCapacityRules',
          {
            'branch_id': branchId,
            'branch_service_id': branchServiceId,
            'rules': [
              {
                'resource_type': resourceType,
                'units_per_quantity': 1,
                'is_required': true,
              },
            ],
          },
          aggregateId: brandId,
          intentId: intentId,
        );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.version);
  }
}
