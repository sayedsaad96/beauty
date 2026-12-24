import 'dart:typed_data';

import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/media/image_compressor.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:beauty/features/brand_onboarding/domain/brand_onboarding_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract interface class BrandOnboardingRepository {
  Future<BrandOnboardingBootstrap> loadBootstrap();

  Future<Result<BrandDraft, CommandError>> createDraft({
    required String brandType,
    required String name,
    required String slug,
    required String intentId,
  });

  Future<Result<int, CommandError>> updateBrand({
    required String brandId,
    required int expectedVersion,
    required Map<String, dynamic> fields,
    required String intentId,
  });

  Future<Result<String, CommandError>> uploadBrandImage({
    required String brandId,
    required Uint8List sourceBytes,
    required int width,
    required int height,
    required String intentId,
  });

  Future<Result<String, CommandError>> upsertPrimaryBranch({
    required String brandId,
    required String name,
    required String areaId,
    required String addressText,
    required bool acceptsHomeService,
    required String intentId,
  });

  Future<Result<String, CommandError>> upsertDefaultResource({
    required String brandId,
    required String branchId,
    required String resourceType,
    required String name,
    required String intentId,
  });

  Future<Result<String, CommandError>> upsertFirstService({
    required String brandId,
    required String branchId,
    required String categoryId,
    required String name,
    required double priceAmount,
    required int durationMin,
    required List<String> locationModes,
    required String depositMode,
    required double depositValue,
    required bool requiresApproval,
    required String resourceType,
    required String intentId,
  });

  Future<Result<int, CommandError>> publishPolicy({
    required String brandId,
    required int freeCancelHours,
    required int freeRescheduleHours,
    String? depositInstructions,
    required String intentId,
  });

  Future<Result<int, CommandError>> publishBrand({
    required String brandId,
    required int expectedVersion,
    required String intentId,
  });
}

final imageCompressorProvider = Provider<ImageCompressor>(
  (ref) => const FlutterImageCompressor(),
);

final brandOnboardingRepositoryProvider = Provider<BrandOnboardingRepository>(
  (ref) =>
      SupabaseBrandOnboardingRepository(ref.watch(supabaseClientProvider), ref),
);

final class SupabaseBrandOnboardingRepository
    implements BrandOnboardingRepository {
  SupabaseBrandOnboardingRepository(this._client, this._ref);

  final SupabaseClient _client;
  final Ref _ref;

  @override
  Future<BrandOnboardingBootstrap> loadBootstrap() async {
    final areasRows = await _client
        .from('v_public_areas')
        .select('id,name_ar')
        .eq('level', 'DISTRICT')
        .order('sort');
    final categoryRows = await _client
        .from('v_public_categories')
        .select('id,name_ar')
        .order('sort');
    final areas = (areasRows as List)
        .map(
          (r) => LookupOption(
            id: r['id'] as String,
            label: r['name_ar'] as String,
          ),
        )
        .toList();
    final categories = (categoryRows as List)
        .map(
          (r) => LookupOption(
            id: r['id'] as String,
            label: r['name_ar'] as String,
          ),
        )
        .toList();

    BrandDraft? draft;
    final userId = _client.auth.currentSession?.user.id;
    if (userId != null) {
      final rows = await _client
          .from('brands')
          .select(
            'id,brand_type,name,slug,brand_status,version,description,whatsapp_e164,primary_area_id,logo_media_id,cover_media_id',
          )
          .eq('brand_status', 'DRAFT')
          .limit(1);
      if ((rows as List).isNotEmpty) {
        final row = Map<String, dynamic>.from(rows.first as Map);
        draft = BrandDraft(
          id: row['id'] as String,
          brandType: row['brand_type'] as String,
          name: row['name'] as String,
          slug: row['slug'] as String,
          status: row['brand_status'] as String,
          version: (row['version'] as num?)?.toInt() ?? 1,
          description: row['description'] as String?,
          whatsappE164: row['whatsapp_e164'] as String?,
          primaryAreaId: row['primary_area_id'] as String?,
          logoMediaId: row['logo_media_id'] as String?,
          coverMediaId: row['cover_media_id'] as String?,
        );
      }
    }

    return BrandOnboardingBootstrap(
      areas: areas,
      categories: categories,
      existingDraft: draft,
    );
  }

  @override
  Future<Result<BrandDraft, CommandError>> createDraft({
    required String brandType,
    required String name,
    required String slug,
    required String intentId,
  }) async {
    final res = await _ref.read(commandClientProvider).send('brand.create', {
      'brand_type': brandType,
      'name': name.trim(),
      'slug': slug.trim().toLowerCase(),
    }, intentId: intentId);
    if (!res.isSuccess) return Result.failure(res.error!);
    final data = res.value!;
    return Result.success(
      BrandDraft(
        id: data.entityId,
        brandType: brandType,
        name: name.trim(),
        slug: slug.trim().toLowerCase(),
        status: data.state,
        version: data.version,
      ),
    );
  }

  @override
  Future<Result<int, CommandError>> updateBrand({
    required String brandId,
    required int expectedVersion,
    required Map<String, dynamic> fields,
    required String intentId,
  }) async {
    final res = await _ref
        .read(commandClientProvider)
        .send(
          'brand.update',
          fields,
          aggregateId: brandId,
          expectedVersion: expectedVersion,
          intentId: intentId,
        );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.version);
  }

  @override
  Future<Result<String, CommandError>> uploadBrandImage({
    required String brandId,
    required Uint8List sourceBytes,
    required int width,
    required int height,
    required String intentId,
  }) async {
    final compressed = await _ref
        .read(imageCompressorProvider)
        .compress(
          sourceBytes: sourceBytes,
          sourceWidth: width,
          sourceHeight: height,
        );
    final req = await _ref.read(commandClientProvider).send(
      'media.requestUpload',
      {
        'owner_type': 'BRAND',
        'owner_id': brandId,
        'mime': compressed.mimeType,
        'bytes': compressed.fullBytes.length,
      },
      intentId: '$intentId.request',
    );
    if (!req.isSuccess) return Result.failure(req.error!);
    final assetId = req.value!.entityId;
    final finalize = await _ref
        .read(commandClientProvider)
        .send(
          'media.finalize',
          const {},
          aggregateId: assetId,
          intentId: '$intentId.finalize',
        );
    if (!finalize.isSuccess) return Result.failure(finalize.error!);
    return Result.success(assetId);
  }

  @override
  Future<Result<String, CommandError>> upsertPrimaryBranch({
    required String brandId,
    required String name,
    required String areaId,
    required String addressText,
    required bool acceptsHomeService,
    required String intentId,
  }) async {
    final res = await _ref
        .read(commandClientProvider)
        .send(
          'branch.upsert',
          {
            'name': name.trim(),
            'area_id': areaId,
            'address_text': addressText.trim(),
            'is_primary': true,
            'status': 'ACTIVE',
            'accepts_home_service': acceptsHomeService,
          },
          aggregateId: brandId,
          intentId: intentId,
        );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.entityId);
  }

  @override
  Future<Result<String, CommandError>> upsertDefaultResource({
    required String brandId,
    required String branchId,
    required String resourceType,
    required String name,
    required String intentId,
  }) async {
    final res = await _ref
        .read(commandClientProvider)
        .send(
          'resource.upsert',
          {
            'branch_id': branchId,
            'name': name.trim(),
            'resource_type': resourceType,
            'capacity_units': 1,
            'is_active': true,
          },
          aggregateId: brandId,
          intentId: intentId,
        );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.entityId);
  }

  @override
  Future<Result<String, CommandError>> upsertFirstService({
    required String brandId,
    required String branchId,
    required String categoryId,
    required String name,
    required double priceAmount,
    required int durationMin,
    required List<String> locationModes,
    required String depositMode,
    required double depositValue,
    required bool requiresApproval,
    required String resourceType,
    required String intentId,
  }) async {
    final svcRes = await _ref
        .read(commandClientProvider)
        .send(
          'service.upsert',
          {'category_id': categoryId, 'name': name.trim(), 'is_active': true},
          aggregateId: brandId,
          intentId: '$intentId.service',
        );
    if (!svcRes.isSuccess) return Result.failure(svcRes.error!);
    final serviceId = svcRes.value!.entityId;

    final bsRes = await _ref
        .read(commandClientProvider)
        .send(
          'branchService.upsert',
          {
            'branch_id': branchId,
            'service_id': serviceId,
            'price_amount': priceAmount,
            'duration_min': durationMin,
            'location_modes': locationModes,
            'deposit_mode': depositMode,
            'deposit_value': depositMode == 'NONE' ? 0 : depositValue,
            'requires_approval': requiresApproval,
            'hold_policy': depositMode == 'NONE' ? 'NONE' : 'HOLD_ON_DEPOSIT',
            'max_quantity': 1,
            'is_active': true,
          },
          aggregateId: brandId,
          intentId: '$intentId.branchService',
        );
    if (!bsRes.isSuccess) return Result.failure(bsRes.error!);
    final branchServiceId = bsRes.value!.entityId;

    final ruleRes = await _ref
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
          intentId: '$intentId.rules',
        );
    if (!ruleRes.isSuccess) return Result.failure(ruleRes.error!);
    return Result.success(branchServiceId);
  }

  @override
  Future<Result<int, CommandError>> publishPolicy({
    required String brandId,
    required int freeCancelHours,
    required int freeRescheduleHours,
    String? depositInstructions,
    required String intentId,
  }) async {
    final res = await _ref
        .read(commandClientProvider)
        .send(
          'policy.publishVersion',
          {
            'cancellation_rules': {'free_hours_before': freeCancelHours},
            'reschedule_rules': {'free_hours_before': freeRescheduleHours},
            'refund_rules': {'mode': 'FULL_BEFORE_CUTOFF'},
            if (depositInstructions != null &&
                depositInstructions.trim().isNotEmpty)
              'deposit_instructions_text': depositInstructions.trim(),
          },
          aggregateId: brandId,
          intentId: intentId,
        );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.version);
  }

  @override
  Future<Result<int, CommandError>> publishBrand({
    required String brandId,
    required int expectedVersion,
    required String intentId,
  }) async {
    final res = await _ref
        .read(commandClientProvider)
        .send(
          'brand.publish',
          const {},
          aggregateId: brandId,
          expectedVersion: expectedVersion,
          intentId: intentId,
        );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.version);
  }
}
