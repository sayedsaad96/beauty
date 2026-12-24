import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:beauty/features/discovery/home/domain/home_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract interface class HomeRepository {
  Future<HomeFeedData> fetchHome({String? areaId});
}

final homeRepositoryProvider = Provider<HomeRepository>(
  (ref) => SupabaseHomeRepository(ref.watch(supabaseClientProvider)),
);

class SupabaseHomeRepository implements HomeRepository {
  SupabaseHomeRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<HomeFeedData> fetchHome({String? areaId}) async {
    final isAuthenticated = _client.auth.currentSession != null;

    final areaRows = await _client
        .from('v_public_areas')
        .select('id,name_ar')
        .eq('is_active', true)
        .order('sort')
        .limit(20);
    final areas = areaRows
        .map(
          (r) => HomeAreaChip(
            id: r['id'] as String,
            nameAr: r['name_ar'] as String? ?? '',
          ),
        )
        .toList();

    final catRows = await _client
        .from('v_public_categories')
        .select('id,slug,name_ar')
        .eq('is_active', true)
        .order('sort')
        .limit(12);
    final categories = catRows
        .map(
          (r) => HomeCategoryItem(
            id: r['id'] as String,
            slug: r['slug'] as String? ?? '',
            nameAr: r['name_ar'] as String? ?? '',
          ),
        )
        .toList();

    final editorialRaw = await _client.rpc<List<dynamic>>(
      'public_home_content_for_area',
      params: {'p_area_id': areaId},
    );
    final editorial = editorialRaw
        .cast<Map<String, dynamic>>()
        .map(
          (r) => HomeEditorialBanner(
            id: r['id'] as String,
            title: r['title'] as String? ?? '',
            subtitle: r['subtitle'] as String?,
            placement: r['placement'] as String? ?? 'BANNER',
            coverPublicPath: r['cover_public_path'] as String?,
          ),
        )
        .toList();

    final lookRows = await _client
        .from('v_public_portfolio')
        .select('id,brand_id,title,public_path,bookable_now,linked_services')
        .order('published_at', ascending: false)
        .limit(12);
    final trendingLooks = lookRows.map((r) {
      num? minPrice;
      final linked = r['linked_services'];
      if (r['bookable_now'] == true && linked is List) {
        for (final entry in linked) {
          if (entry is Map<String, dynamic>) {
            final price = entry['price_amount'] as num?;
            if (price != null && (minPrice == null || price < minPrice)) {
              minPrice = price;
            }
          }
        }
      }
      return HomeLookCardItem(
        id: r['id'] as String,
        brandId: r['brand_id'] as String,
        title: r['title'] as String?,
        publicPath: r['public_path'] as String? ?? '',
        bookableNow: r['bookable_now'] == true,
        minPriceAmount: minPrice,
      );
    }).toList();

    final brandSearchRaw = await _client.rpc<List<dynamic>>(
      'search_catalog',
      params: {'kind': 'BRAND', 'area_id': areaId, 'limit': 20},
    );
    final brandSearchRows = brandSearchRaw.cast<Map<String, dynamic>>();
    final brandIds = brandSearchRows
        .map((r) => r['brand_id'] as String?)
        .whereType<String>()
        .toList(growable: false);
    final brandTypeMap = <String, String>{};
    if (brandIds.isNotEmpty) {
      final typeRows = await _client
          .from('v_public_brands')
          .select('id,brand_type')
          .inFilter('id', brandIds);
      for (final row in typeRows) {
        brandTypeMap[row['id'] as String] =
            row['brand_type'] as String? ?? 'MAKEUP_ARTIST';
      }
    }

    final artists = <HomeBrandSummary>[];
    final centers = <HomeBrandSummary>[];
    for (final row in brandSearchRows) {
      final bid = row['brand_id'] as String? ?? '';
      final type = brandTypeMap[bid] ?? 'MAKEUP_ARTIST';
      final summary = HomeBrandSummary(
        id: bid,
        name: row['name'] as String? ?? '',
        brandType: type,
        coverPublicPath: row['cover_public_path'] as String?,
        minPrice: row['min_price'] as num?,
        verifiedRatingAverage: row['verified_rating_average'] as num?,
        verifiedRatingCount:
            (row['verified_rating_count'] as num?)?.toInt() ?? 0,
      );
      if (summary.isBeautyCenter) {
        centers.add(summary);
      } else {
        artists.add(summary);
      }
    }

    HomeRebookSuggestion? rebook;
    if (isAuthenticated) {
      final bookingRows = await _client
          .from('v_my_bookings')
          .select('id,brand_id,branch_id,code')
          .eq('booking_status', 'COMPLETED')
          .order('completed_at', ascending: false)
          .limit(1);
      if (bookingRows.isNotEmpty) {
        final b = bookingRows.first;
        rebook = HomeRebookSuggestion(
          bookingId: b['id'] as String,
          brandId: b['brand_id'] as String,
          branchId: b['branch_id'] as String,
          code: b['code'] as String? ?? '',
        );
      }
    }

    return HomeFeedData(
      areas: areas,
      categories: categories,
      editorial: editorial,
      trendingLooks: trendingLooks,
      artists: artists,
      centers: centers,
      rebookSuggestion: rebook,
      isAuthenticated: isAuthenticated,
    );
  }
}
