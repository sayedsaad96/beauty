import 'dart:convert';

import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:beauty/features/collab_business/directory/domain/directory_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract interface class DirectoryRepository {
  Future<List<DirectoryAreaOption>> fetchAreas();

  Future<DirectorySearchResult> search({
    required String brandId,
    required DirectoryFilter filter,
    int offset = 0,
    int limit = 20,
    required String intentId,
  });

  Future<DirectoryProfileResult> fetchProfile({
    required String brandId,
    required String modelUserId,
    int portfolioOffset = 0,
    required String intentId,
  });

  Future<List<InviteCastingOption>> fetchInvitableCastings(String brandId);

  Future<Result<String, CommandError>> inviteToCasting({
    required String castingId,
    required String modelUserId,
    required String intentId,
  });
}

final directoryRepositoryProvider = Provider<DirectoryRepository>(
  (ref) => SupabaseDirectoryRepository(ref.watch(supabaseClientProvider), ref),
);

final class SupabaseDirectoryRepository implements DirectoryRepository {
  SupabaseDirectoryRepository(this._client, this._ref);

  final SupabaseClient _client;
  final Ref _ref;

  @override
  Future<List<DirectoryAreaOption>> fetchAreas() async {
    final rows = await _client
        .from('v_public_areas')
        .select('id,name_ar')
        .order('name_ar');
    return rows
        .map(
          (r) => DirectoryAreaOption(
            id: r['id'] as String,
            name: r['name_ar'] as String? ?? '',
          ),
        )
        .toList(growable: false);
  }

  @override
  Future<DirectorySearchResult> search({
    required String brandId,
    required DirectoryFilter filter,
    int offset = 0,
    int limit = 20,
    required String intentId,
  }) async {
    final boundedOffset = offset.clamp(0, 200);
    final boundedLimit = limit.clamp(1, 20);
    final payload = <String, dynamic>{
      'brand_id': brandId,
      'limit': boundedLimit,
      'offset': boundedOffset,
      if (filter.areaId != null && filter.areaId!.isNotEmpty)
        'area_id': filter.areaId,
      if (filter.workType != null && filter.workType!.trim().isNotEmpty)
        'work_type': filter.workType!.trim(),
      if (filter.compensationType != null &&
          filter.compensationType!.isNotEmpty)
        'compensation_type': filter.compensationType,
      if (filter.hasOpenCall) 'has_open_call': true,
    };
    final res = await _ref
        .read(commandClientProvider)
        .send('directory.search', payload, intentId: intentId);
    if (!res.isSuccess) {
      final err = res.error!;
      if (err.code == 'RATE_LIMITED' ||
          err.messageKey == 'DIRECTORY_DAILY_LIMIT') {
        return DirectorySearchResult(
          items: const [],
          isQuotaReached: true,
          quotaResetAt: _extractResetAt(err.nextAction),
        );
      }
      if (err.code == 'FORBIDDEN_SCOPE' || err.code == 'NOT_TRUSTED') {
        return const DirectorySearchResult(items: [], isForbidden: true);
      }
      throw StateError(err.messageKey);
    }
    final decoded = _decodeJsonMap(res.value!.nextAction);
    final rawItems = decoded['items'];
    final items = rawItems is List
        ? rawItems
              .whereType<Map<dynamic, dynamic>>()
              .map(
                (e) => DirectoryModelSummary.fromJson(
                  Map<String, dynamic>.from(e),
                ),
              )
              .toList(growable: false)
        : const <DirectoryModelSummary>[];
    final nextOffset = (decoded['next_offset'] as num?)?.toInt();
    return DirectorySearchResult(
      items: items,
      nextOffset: nextOffset != null && nextOffset <= 200 ? nextOffset : null,
    );
  }

  @override
  Future<DirectoryProfileResult> fetchProfile({
    required String brandId,
    required String modelUserId,
    int portfolioOffset = 0,
    required String intentId,
  }) async {
    final res = await _ref.read(commandClientProvider).send(
      'directory.profile',
      {
        'brand_id': brandId,
        'model_user_id': modelUserId,
        'portfolio_offset': portfolioOffset.clamp(0, 200),
      },
      intentId: intentId,
    );
    if (!res.isSuccess) {
      final err = res.error!;
      if (err.code == 'RATE_LIMITED' ||
          err.messageKey == 'DIRECTORY_DAILY_LIMIT') {
        return DirectoryProfileResult(
          isQuotaReached: true,
          quotaResetAt: _extractResetAt(err.nextAction),
        );
      }
      if (err.code == 'FORBIDDEN_SCOPE' || err.code == 'NOT_TRUSTED') {
        return const DirectoryProfileResult(isForbidden: true);
      }
      if (err.code == 'NOT_FOUND') {
        return const DirectoryProfileResult(isNotFound: true);
      }
      throw StateError(err.messageKey);
    }
    final decoded = _decodeJsonMap(res.value!.nextAction);
    final rawProfile = decoded['profile'];
    if (rawProfile is! Map) {
      return const DirectoryProfileResult(isNotFound: true);
    }
    return DirectoryProfileResult(
      profile: DirectoryModelProfile.fromJson(
        Map<String, dynamic>.from(rawProfile),
      ),
    );
  }

  @override
  Future<List<InviteCastingOption>> fetchInvitableCastings(
    String brandId,
  ) async {
    final rows = await _client
        .from('v_brand_castings')
        .select('id,title,casting_status')
        .eq('brand_id', brandId)
        .inFilter('casting_status', const ['DRAFT', 'PUBLISHED'])
        .order('id');
    return rows
        .map(
          (r) => InviteCastingOption(
            id: r['id'] as String,
            title: r['title'] as String? ?? '',
            status: r['casting_status'] as String? ?? 'DRAFT',
          ),
        )
        .toList(growable: false);
  }

  @override
  Future<Result<String, CommandError>> inviteToCasting({
    required String castingId,
    required String modelUserId,
    required String intentId,
  }) async {
    final res = await _ref.read(commandClientProvider).send(
      'casting.inviteModel',
      {'casting_id': castingId, 'model_user_id': modelUserId},
      intentId: intentId,
    );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.entityId);
  }

  Map<String, dynamic> _decodeJsonMap(String? raw) {
    if (raw == null || raw.isEmpty) return const {};
    try {
      final value = jsonDecode(raw);
      return value is Map ? Map<String, dynamic>.from(value) : const {};
    } catch (_) {
      return const {};
    }
  }

  String? _extractResetAt(String? raw) {
    final map = _decodeJsonMap(raw);
    return map['reset_at'] as String?;
  }
}
