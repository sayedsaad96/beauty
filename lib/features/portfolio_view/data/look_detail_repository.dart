import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:beauty/features/portfolio_view/domain/look_detail_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract interface class LookDetailRepository {
  Future<LookDetailData?> fetchLook(String lookId);

  Future<String?> recordDiscoveryTouch(
    String brandId, {
    required String intentId,
  });

  Future<Result<bool, CommandError>> setSaved({
    required String lookId,
    required bool saved,
    required String intentId,
  });
}

final lookDetailRepositoryProvider = Provider<LookDetailRepository>(
  (ref) => SupabaseLookDetailRepository(ref, ref.watch(supabaseClientProvider)),
);

class SupabaseLookDetailRepository implements LookDetailRepository {
  SupabaseLookDetailRepository(this._ref, this._client);

  final Ref _ref;
  final SupabaseClient _client;

  @override
  Future<LookDetailData?> fetchLook(String lookId) async {
    final rows = await _client
        .from('v_public_portfolio')
        .select(
          'id,brand_id,title,caption,category_id,public_path,share_path,linked_services,bookable_now',
        )
        .eq('id', lookId)
        .limit(1);
    if (rows.isEmpty) return null;
    final row = rows.first;
    final brandId = row['brand_id'] as String;

    final brandRows = await _client
        .from('v_public_brands')
        .select('id,name,slug')
        .eq('id', brandId)
        .limit(1);
    if (brandRows.isEmpty) return null;
    final brand = brandRows.first;

    String? categoryName;
    final catId = row['category_id'] as String?;
    if (catId != null) {
      final cats = await _client
          .from('v_public_categories')
          .select('name_ar')
          .eq('id', catId)
          .limit(1);
      if (cats.isNotEmpty) categoryName = cats.first['name_ar'] as String?;
    }

    final branchRows = await _client
        .from('v_public_branches')
        .select('id,name')
        .eq('brand_id', brandId);
    final branchNames = <String, String>{
      for (final b in branchRows) b['id'] as String: b['name'] as String? ?? '',
    };

    final rawLinked = row['linked_services'];
    final linked = <LookLinkedService>[];
    if (rawLinked is List) {
      for (final entry in rawLinked) {
        if (entry is Map<String, dynamic>) {
          final bid = entry['branch_id'] as String? ?? '';
          linked.add(
            LookLinkedService(
              branchServiceId:
                  entry['branch_service_id'] as String? ??
                  entry['id'] as String? ??
                  '',
              branchId: bid,
              branchName:
                  entry['branch_name'] as String? ?? branchNames[bid] ?? '',
              serviceName: entry['name'] as String? ?? '',
              priceAmount: (entry['price_amount'] as num?) ?? 0,
              durationMin: (entry['duration_min'] as num?)?.toInt() ?? 0,
              isActive: entry['is_active'] != false,
            ),
          );
        }
      }
    }

    final otherRows = await _client
        .from('v_public_portfolio')
        .select('id,title,public_path,bookable_now')
        .eq('brand_id', brandId)
        .neq('id', lookId)
        .order('sort')
        .limit(6);
    final otherWorks = otherRows
        .map(
          (r) => LookOtherWork(
            id: r['id'] as String,
            title: r['title'] as String?,
            publicPath: r['public_path'] as String? ?? '',
            bookableNow: r['bookable_now'] == true,
          ),
        )
        .toList();

    var isSaved = false;
    if (_client.auth.currentSession != null) {
      try {
        final saveRows = await _client
            .from('v_my_saves')
            .select('target_id')
            .eq('target_type', 'LOOK')
            .eq('target_id', lookId)
            .limit(1);
        isSaved = saveRows.isNotEmpty;
      } catch (_) {
        isSaved = false;
      }
    }

    return LookDetailData(
      id: row['id'] as String,
      brandId: brandId,
      brandName: brand['name'] as String? ?? '',
      brandSlug: brand['slug'] as String? ?? '',
      title: row['title'] as String?,
      caption: row['caption'] as String?,
      categoryName: categoryName,
      publicPath: row['public_path'] as String? ?? '',
      sharePath: row['share_path'] as String?,
      bookableNow: row['bookable_now'] == true,
      linkedServices: linked,
      otherWorks: otherWorks,
      isSaved: isSaved,
    );
  }

  @override
  Future<String?> recordDiscoveryTouch(
    String brandId, {
    required String intentId,
  }) async {
    try {
      final res = await _ref.read(commandClientProvider).send(
        'attribution.touch',
        {'kind': 'DISCOVERY', 'brand_id': brandId},
        intentId: intentId,
      );
      return res.isSuccess ? res.value?.nextAction : null;
    } catch (_) {
      // Non-blocking attribution touch.
      return null;
    }
  }

  @override
  Future<Result<bool, CommandError>> setSaved({
    required String lookId,
    required bool saved,
    required String intentId,
  }) async {
    final res = await _ref.read(commandClientProvider).send('portfolio.save', {
      'target_type': 'LOOK',
      'target_id': lookId,
      'saved': saved,
    }, intentId: intentId);
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(saved);
  }
}
