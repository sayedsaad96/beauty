import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:beauty/features/insights/domain/insights_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract interface class InsightsRepository {
  Future<BrandInsightsData> fetchInsights(
    String brandId, {
    bool extended90Days = false,
  });
}

final insightsRepositoryProvider = Provider<InsightsRepository>(
  (ref) => SupabaseInsightsRepository(ref.watch(supabaseClientProvider)),
);

class SupabaseInsightsRepository implements InsightsRepository {
  SupabaseInsightsRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<BrandInsightsData> fetchInsights(
    String brandId, {
    bool extended90Days = false,
  }) async {
    var hasExtended = false;
    try {
      final entRows = await _client
          .from('v_my_brand_entitlement')
          .select('limits')
          .eq('brand_id', brandId)
          .limit(1);
      if (entRows.isNotEmpty) {
        final limits = entRows.first['limits'] as Map<String, dynamic>?;
        hasExtended = limits?['insights_level'] == 'EXTENDED_90D';
      }
    } catch (_) {
      hasExtended = false;
    }

    final useExtended = extended90Days && hasExtended;
    final viewName = useExtended
        ? 'v_brand_insights_extended'
        : 'v_brand_insights_basic';
    final rows = await _client
        .from(viewName)
        .select('*')
        .eq('brand_id', brandId)
        .limit(1);
    if (rows.isEmpty) {
      return BrandInsightsData(
        brandId: brandId,
        days: useExtended ? 90 : 30,
        hasExtendedAccess: hasExtended,
        marketplaceCount: 0,
        brandLinkCount: 0,
        manualExternalCount: 0,
        confirmed: 0,
        completed: 0,
        cancelled: 0,
        noShow: 0,
        pendingRequests: 0,
      );
    }
    final r = rows.first;
    final byOrigin =
        r['bookings_by_origin'] as Map<String, dynamic>? ?? const {};
    return BrandInsightsData(
      brandId: brandId,
      days: (r['days'] as num?)?.toInt() ?? (useExtended ? 90 : 30),
      hasExtendedAccess: hasExtended,
      marketplaceCount:
          (byOrigin['MARKETPLACE_DISCOVERY'] as num?)?.toInt() ?? 0,
      brandLinkCount: (byOrigin['BRAND_SHARE_LINK'] as num?)?.toInt() ?? 0,
      manualExternalCount: (byOrigin['MANUAL_EXTERNAL'] as num?)?.toInt() ?? 0,
      confirmed: (r['confirmed'] as num?)?.toInt() ?? 0,
      completed: (r['completed'] as num?)?.toInt() ?? 0,
      cancelled: (r['cancelled'] as num?)?.toInt() ?? 0,
      noShow: (r['no_show'] as num?)?.toInt() ?? 0,
      pendingRequests: (r['pending_requests'] as num?)?.toInt() ?? 0,
      returningPct: r['returning_pct'] as num?,
      occupancyPct: r['occupancy_pct'] as num?,
    );
  }
}
