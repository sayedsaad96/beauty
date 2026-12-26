import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:beauty/features/brand_profile/domain/brand_profile_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

typedef ExternalUrlLauncher = Future<bool> Function(Uri uri);

final externalUrlLauncherProvider = Provider<ExternalUrlLauncher>(
  (ref) =>
      (uri) => launchUrl(uri, mode: LaunchMode.externalApplication),
);

abstract interface class BrandProfileRepository {
  Future<BrandProfileData?> fetchById(String brandId);
  Future<BrandProfileData?> fetchBySlug(String slug);
  Future<String?> recordDiscoveryTouch(
    String brandId, {
    required String intentId,
  });
  Future<Result<bool, CommandError>> setSaved({
    required String brandId,
    required bool saved,
    required String intentId,
  });
}

final brandProfileRepositoryProvider = Provider<BrandProfileRepository>(
  (ref) =>
      SupabaseBrandProfileRepository(ref, ref.watch(supabaseClientProvider)),
);

class SupabaseBrandProfileRepository implements BrandProfileRepository {
  SupabaseBrandProfileRepository(this._ref, this._client);

  final Ref _ref;
  final SupabaseClient _client;

  @override
  Future<BrandProfileData?> fetchById(String brandId) async {
    final rows = await _client
        .from('v_public_brands')
        .select('id,slug,brand_type,name,description,whatsapp_e164,share_path')
        .eq('id', brandId)
        .limit(1);
    if (rows.isEmpty) return null;
    return _hydrate(rows.first);
  }

  @override
  Future<BrandProfileData?> fetchBySlug(String slug) async {
    final rows = await _client
        .from('v_public_brands')
        .select('id,slug,brand_type,name,description,whatsapp_e164,share_path')
        .eq('slug', slug)
        .limit(1);
    if (rows.isEmpty) return null;
    return _hydrate(rows.first);
  }

  Future<BrandProfileData> _hydrate(Map<String, dynamic> brand) async {
    final brandId = brand['id'] as String;

    final branchRows = await _client
        .from('v_public_branches')
        .select('id,name,address_text,timezone,is_primary,accepts_home_service')
        .eq('brand_id', brandId);
    final branchIds = branchRows
        .map((r) => r['id'] as String)
        .toList(growable: false);

    final hourRows = branchIds.isEmpty
        ? <dynamic>[]
        : await _client
              .from('v_public_hours')
              .select('branch_id,weekday,opens_at,closes_at')
              .inFilter('branch_id', branchIds);
    final coverageRows = branchIds.isEmpty
        ? <dynamic>[]
        : await _client
              .from('v_public_coverage')
              .select('branch_id,area_id,travel_fee_amount,travel_buffer_min')
              .inFilter('branch_id', branchIds);

    final areaIds = coverageRows
        .map((r) => (r as Map<String, dynamic>)['area_id'] as String?)
        .whereType<String>()
        .toSet()
        .toList(growable: false);
    final areaNames = <String, String>{};
    if (areaIds.isNotEmpty) {
      final aRows = await _client
          .from('v_public_areas')
          .select('id,name_ar')
          .inFilter('id', areaIds);
      for (final a in aRows) {
        areaNames[a['id'] as String] = a['name_ar'] as String? ?? '';
      }
    }

    final branches = branchRows.map((b) {
      final bid = b['id'] as String;
      final hours = hourRows
          .cast<Map<String, dynamic>>()
          .where((h) => h['branch_id'] == bid)
          .map(
            (h) => BrandProfileHour(
              weekday: (h['weekday'] as num?)?.toInt() ?? 0,
              opensAt: h['opens_at'] as String? ?? '',
              closesAt: h['closes_at'] as String? ?? '',
            ),
          )
          .toList();
      final cov = coverageRows
          .cast<Map<String, dynamic>>()
          .where((c) => c['branch_id'] == bid)
          .map(
            (c) => BrandProfileCoverage(
              areaId: c['area_id'] as String,
              areaName: areaNames[c['area_id']] ?? '',
              travelFeeAmount: (c['travel_fee_amount'] as num?) ?? 0,
              travelBufferMin: (c['travel_buffer_min'] as num?)?.toInt() ?? 0,
            ),
          )
          .toList();
      return BrandProfileBranch(
        id: bid,
        name: b['name'] as String? ?? '',
        addressText: b['address_text'] as String?,
        timezone: b['timezone'] as String? ?? 'Africa/Cairo',
        isPrimary: b['is_primary'] == true,
        acceptsHomeService: b['accepts_home_service'] == true,
        hours: hours,
        coverageAreas: cov,
      );
    }).toList();

    final serviceRows = await _client
        .from('v_public_services')
        .select(
          'id,branch_id,service_id,name,description,price_amount,duration_min,location_modes,requires_approval,deposit_mode,deposit_value',
        )
        .eq('brand_id', brandId);
    final services = serviceRows
        .map(
          (s) => BrandProfileService(
            branchServiceId: s['id'] as String,
            branchId: s['branch_id'] as String,
            serviceId: s['service_id'] as String,
            name: s['name'] as String? ?? '',
            description: s['description'] as String?,
            priceAmount: (s['price_amount'] as num?) ?? 0,
            durationMin: (s['duration_min'] as num?)?.toInt() ?? 0,
            locationModes:
                (s['location_modes'] as List?)?.whereType<String>().toList() ??
                const ['IN_BRANCH'],
            requiresApproval: s['requires_approval'] == true,
            depositMode: s['deposit_mode'] as String? ?? 'NONE',
            depositValue: (s['deposit_value'] as num?) ?? 0,
          ),
        )
        .toList();

    final workRows = await _client
        .from('v_public_portfolio')
        .select('id,title,public_path,bookable_now')
        .eq('brand_id', brandId)
        .order('sort');
    final works = workRows
        .map(
          (w) => BrandProfileWork(
            id: w['id'] as String,
            title: w['title'] as String?,
            publicPath: w['public_path'] as String? ?? '',
            bookableNow: w['bookable_now'] == true,
          ),
        )
        .toList();

    final reviewRows = await _client
        .from('v_public_service_reviews')
        .select('id,rating,body,author_name,reply_body')
        .eq('brand_id', brandId)
        .order('created_at', ascending: false);
    final reviews = reviewRows
        .map(
          (r) => BrandProfileReview(
            id: r['id'] as String,
            rating: (r['rating'] as num?)?.toInt() ?? 0,
            body: r['body'] as String?,
            authorName: r['author_name'] as String? ?? 'عميلة موثّقة',
            replyBody: r['reply_body'] as String?,
          ),
        )
        .toList();

    num? avg;
    var count = 0;
    try {
      final ratingRows = await _client
          .from('v_public_brand_ratings')
          .select('verified_rating_average,verified_rating_count')
          .eq('brand_id', brandId)
          .limit(1);
      if (ratingRows.isNotEmpty) {
        avg = ratingRows.first['verified_rating_average'] as num?;
        count =
            (ratingRows.first['verified_rating_count'] as num?)?.toInt() ?? 0;
      }
    } catch (_) {
      avg = null;
      count = 0;
    }

    var isSaved = false;
    if (_client.auth.currentSession != null) {
      try {
        final saveRows = await _client
            .from('v_my_saves')
            .select('target_id')
            .eq('target_type', 'BRAND')
            .eq('target_id', brandId)
            .limit(1);
        isSaved = saveRows.isNotEmpty;
      } catch (_) {
        isSaved = false;
      }
    }

    return BrandProfileData(
      id: brandId,
      slug: brand['slug'] as String? ?? '',
      brandType: brand['brand_type'] as String? ?? 'MAKEUP_ARTIST',
      name: brand['name'] as String? ?? '',
      description: brand['description'] as String?,
      whatsappE164: brand['whatsapp_e164'] as String?,
      sharePath: brand['share_path'] as String?,
      branches: branches,
      services: services,
      works: works,
      reviews: reviews,
      verifiedRatingAverage: avg,
      verifiedRatingCount: count,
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
    required String brandId,
    required bool saved,
    required String intentId,
  }) async {
    final res = await _ref.read(commandClientProvider).send('portfolio.save', {
      'target_type': 'BRAND',
      'target_id': brandId,
      'saved': saved,
    }, intentId: intentId);
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(saved);
  }
}
