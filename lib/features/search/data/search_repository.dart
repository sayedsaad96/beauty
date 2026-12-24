import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:beauty/features/search/domain/search_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract interface class SearchRepository {
  Future<SearchReferenceData> fetchReferenceData();

  Future<SearchPageResult> search(
    SearchFilterState filter, {
    Map<String, dynamic>? cursor,
    int limit = 20,
  });
}

final searchRepositoryProvider = Provider<SearchRepository>(
  (ref) => SupabaseSearchRepository(ref.watch(supabaseClientProvider)),
);

class SupabaseSearchRepository implements SearchRepository {
  SupabaseSearchRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<SearchReferenceData> fetchReferenceData() async {
    final areaRows = await _client
        .from('v_public_areas')
        .select('id,name_ar')
        .eq('is_active', true)
        .order('sort');
    final catRows = await _client
        .from('v_public_categories')
        .select('id,name_ar')
        .eq('is_active', true)
        .order('sort');

    var threshold = 3;
    try {
      final cfgRows = await _client
          .from('v_public_config')
          .select('value')
          .eq('key', 'min_reviews_to_show_rating')
          .limit(1);
      if (cfgRows.isNotEmpty) {
        final raw = cfgRows.first['value'];
        if (raw is num && raw > 0) threshold = raw.toInt();
        if (raw is String) {
          final parsed = int.tryParse(raw);
          if (parsed != null && parsed > 0) threshold = parsed;
        }
      }
    } catch (_) {
      threshold = 3;
    }

    return SearchReferenceData(
      areas: areaRows
          .map(
            (r) => SearchCatalogOption(
              id: r['id'] as String,
              nameAr: r['name_ar'] as String? ?? '',
            ),
          )
          .toList(),
      categories: catRows
          .map(
            (r) => SearchCatalogOption(
              id: r['id'] as String,
              nameAr: r['name_ar'] as String? ?? '',
            ),
          )
          .toList(),
      ratingMinThreshold: threshold,
    );
  }

  @override
  Future<SearchPageResult> search(
    SearchFilterState filter, {
    Map<String, dynamic>? cursor,
    int limit = 20,
  }) async {
    final raw = await _client.rpc<List<dynamic>>(
      'search_catalog',
      params: {
        'q': filter.query.trim().isEmpty ? null : filter.query.trim(),
        'kind': filter.kind,
        'area_id': filter.areaId,
        'category_id': filter.categoryId,
        'location_mode': filter.locationMode,
        'price_min': filter.priceMin,
        'price_max': filter.priceMax,
        'limit': limit,
        'cursor': cursor,
      },
    );
    final rows = raw.cast<Map<String, dynamic>>();
    final items = rows
        .map(
          (r) => SearchCatalogItem(
            resultKind: r['result_kind'] as String? ?? filter.kind,
            refId: r['ref_id'] as String? ?? '',
            brandId: r['brand_id'] as String? ?? '',
            name: r['name'] as String? ?? '',
            coverPublicPath: r['cover_public_path'] as String?,
            lookPublicPath: r['look_public_path'] as String?,
            primaryAreaId: r['primary_area_id'] as String?,
            minPrice: r['min_price'] as num?,
            maxPrice: r['max_price'] as num?,
            requiresDeposit: r['requires_deposit'] == true,
            requiresApproval: r['requires_approval'] == true,
            verifiedRatingAverage: r['verified_rating_average'] as num?,
            verifiedRatingCount:
                (r['verified_rating_count'] as num?)?.toInt() ?? 0,
            nextCursor: r['next_cursor'] as Map<String, dynamic>?,
          ),
        )
        .toList();
    return SearchPageResult(
      items: items,
      nextCursor: items.isNotEmpty ? items.last.nextCursor : null,
      ratingMinThreshold: 3,
    );
  }
}
