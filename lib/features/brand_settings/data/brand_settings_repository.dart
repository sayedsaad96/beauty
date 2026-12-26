import 'dart:convert';

import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/env/env_provider.dart';
import 'package:beauty/core/links/link_resolver.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:beauty/features/brand_settings/domain/brand_settings_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract interface class BrandSettingsRepository {
  Future<BrandSettingsModel> fetchSettings(String brandId);

  Future<Result<int, CommandError>> updateIdentity({
    required String brandId,
    required int expectedVersion,
    required Map<String, dynamic> fields,
    required String intentId,
  });

  Future<Result<int, CommandError>> setBrandPublished({
    required String brandId,
    required int expectedVersion,
    required bool publish,
    required String intentId,
  });

  Future<Result<int, CommandError>> publishPolicyVersion({
    required String brandId,
    required int freeCancelHours,
    required int freeRescheduleHours,
    String? depositInstructions,
    required String intentId,
  });

  Future<Result<String, CommandError>> rotateShareLink({
    required String brandId,
    required String intentId,
  });
}

final brandSettingsRepositoryProvider = Provider<BrandSettingsRepository>(
  (ref) =>
      SupabaseBrandSettingsRepository(ref.watch(supabaseClientProvider), ref),
);

final class SupabaseBrandSettingsRepository implements BrandSettingsRepository {
  SupabaseBrandSettingsRepository(this._client, this._ref);

  final SupabaseClient _client;
  final Ref _ref;

  @override
  Future<BrandSettingsModel> fetchSettings(String brandId) async {
    final row = Map<String, dynamic>.from(
      await _client
          .from('brands')
          .select(
            'id,name,slug,brand_type,brand_status,trust_status,version,description,whatsapp_e164',
          )
          .eq('id', brandId)
          .single(),
    );
    final policyRows = await _client
        .from('policies')
        .select(
          'version,cancellation_rules,reschedule_rules,deposit_instructions_text',
        )
        .eq('brand_id', brandId)
        .order('version', ascending: false)
        .limit(1);
    final policy = (policyRows as List).isNotEmpty
        ? Map<String, dynamic>.from(policyRows.first as Map)
        : const <String, dynamic>{};
    final cancelRules = policy['cancellation_rules'];
    final rescheduleRules = policy['reschedule_rules'];
    final linkRows = await _client
        .from('v_public_brands')
        .select('share_path')
        .eq('id', brandId)
        .limit(1);
    final rawSharePath = (linkRows as List).isNotEmpty
        ? (linkRows.first as Map)['share_path'] as String?
        : null;
    String linkDomain = 'beauty.example';
    try {
      linkDomain = _ref.read(envProvider).linkDomain;
    } catch (_) {
      // Fallback when envProvider is not overridden in isolated tests.
    }
    final shareUrl = buildShareUrl(
      linkDomain: linkDomain,
      sharePath: rawSharePath,
      defaultPrefix: '/b/',
    );

    return BrandSettingsModel(
      id: row['id'] as String,
      name: row['name'] as String,
      slug: row['slug'] as String,
      brandType: row['brand_type'] as String,
      brandStatus: row['brand_status'] as String,
      trustStatus: row['trust_status'] as String? ?? 'NOT_REQUESTED',
      version: (row['version'] as num?)?.toInt() ?? 1,
      isOwner: true,
      canManageSettings: true,
      canManageMedia: true,
      canManageServices: true,
      canManageResources: true,
      canManageTeam: true,
      description: row['description'] as String?,
      whatsappE164: row['whatsapp_e164'] as String?,
      shareUrl: shareUrl,
      freeCancelHours: cancelRules is Map
          ? ((cancelRules['free_hours_before'] as num?)?.toInt() ?? 24)
          : 24,
      freeRescheduleHours: rescheduleRules is Map
          ? ((rescheduleRules['free_hours_before'] as num?)?.toInt() ?? 12)
          : 12,
      depositInstructions: policy['deposit_instructions_text'] as String?,
      policyVersion: (policy['version'] as num?)?.toInt() ?? 1,
    );
  }

  @override
  Future<Result<int, CommandError>> updateIdentity({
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
  Future<Result<int, CommandError>> setBrandPublished({
    required String brandId,
    required int expectedVersion,
    required bool publish,
    required String intentId,
  }) async {
    final res = await _ref
        .read(commandClientProvider)
        .send(
          publish ? 'brand.publish' : 'brand.pause',
          const {},
          aggregateId: brandId,
          expectedVersion: expectedVersion,
          intentId: intentId,
        );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.version);
  }

  @override
  Future<Result<int, CommandError>> publishPolicyVersion({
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
  Future<Result<String, CommandError>> rotateShareLink({
    required String brandId,
    required String intentId,
  }) async {
    final res = await _ref.read(commandClientProvider).send(
      'share.createLink',
      {'target_type': 'BRAND', 'target_id': brandId},
      intentId: intentId,
    );
    if (!res.isSuccess) return Result.failure(res.error!);
    final raw = res.value!.nextAction;
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw) as Map<String, dynamic>;
        final url =
            decoded['url'] as String? ?? decoded['share_url'] as String?;
        if (url != null && url.isNotEmpty) return Result.success(url);
      } catch (_) {
        // Fallback to raw next_action token below.
      }
    }
    return Result.success(raw ?? '');
  }
}
