import 'dart:convert';

import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:beauty/features/saves/domain/saves_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const _recentlyViewedKey = 'beauty_recently_viewed_local_v1';

abstract interface class SavesRepository {
  bool get isAuthenticated;
  Future<List<SavedItemModel>> fetchMySaves();
  Future<Result<bool, CommandError>> setSaved({
    required String targetType,
    required String targetId,
    required bool saved,
    required String intentId,
  });
  Future<List<RecentlyViewedItem>> loadRecentlyViewed();
}

final savesRepositoryProvider = Provider<SavesRepository>(
  (ref) => SupabaseSavesRepository(ref, ref.watch(supabaseClientProvider)),
);

class SupabaseSavesRepository implements SavesRepository {
  SupabaseSavesRepository(this._ref, this._client);

  final Ref _ref;
  final SupabaseClient _client;

  @override
  bool get isAuthenticated => _client.auth.currentSession != null;

  @override
  Future<List<SavedItemModel>> fetchMySaves() async {
    final rows = await _client
        .from('v_my_saves')
        .select(
          'target_type,target_id,available,brand_id,brand_slug,brand_type,brand_name,look_title,bookable_now',
        )
        .order('created_at', ascending: false);
    return rows
        .map(
          (r) => SavedItemModel(
            targetType: r['target_type'] as String? ?? 'LOOK',
            targetId: r['target_id'] as String? ?? '',
            available: r['available'] == true,
            brandId: r['brand_id'] as String?,
            brandSlug: r['brand_slug'] as String?,
            brandType: r['brand_type'] as String?,
            brandName: r['brand_name'] as String?,
            lookTitle: r['look_title'] as String?,
            bookableNow: r['bookable_now'] == true,
          ),
        )
        .toList();
  }

  @override
  Future<Result<bool, CommandError>> setSaved({
    required String targetType,
    required String targetId,
    required bool saved,
    required String intentId,
  }) async {
    final res = await _ref.read(commandClientProvider).send('portfolio.save', {
      'target_type': targetType,
      'target_id': targetId,
      'saved': saved,
    }, intentId: intentId);
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(saved);
  }

  @override
  Future<List<RecentlyViewedItem>> loadRecentlyViewed() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_recentlyViewedKey);
    if (raw == null || raw.isEmpty) return const [];
    try {
      final list = (jsonDecode(raw) as List).cast<Map<String, dynamic>>();
      return list
          .map(
            (e) => RecentlyViewedItem(
              targetType: e['type'] as String? ?? 'LOOK',
              targetId: e['id'] as String? ?? '',
              title: e['title'] as String? ?? '',
            ),
          )
          .toList();
    } catch (_) {
      return const [];
    }
  }
}
