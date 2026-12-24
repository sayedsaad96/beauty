import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:beauty/features/plans/domain/plan_status_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract interface class PlanStatusRepository {
  Future<BrandEntitlementStatus> fetchEntitlement(String brandId);
}

final planStatusRepositoryProvider = Provider<PlanStatusRepository>(
  (ref) => SupabasePlanStatusRepository(ref.watch(supabaseClientProvider)),
);

class SupabasePlanStatusRepository implements PlanStatusRepository {
  SupabasePlanStatusRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<BrandEntitlementStatus> fetchEntitlement(String brandId) async {
    final rows = await _client
        .from('v_my_brand_entitlement')
        .select('brand_id,source,limits,usage,expires_at')
        .eq('brand_id', brandId)
        .limit(1);
    if (rows.isEmpty) {
      throw StateError('Entitlement not found for brand $brandId');
    }
    final row = rows.first;
    final source = row['source'] as String? ?? 'FREE_BASE';
    final limits = row['limits'] as Map<String, dynamic>? ?? const {};
    final usage = row['usage'] as Map<String, dynamic>? ?? const {};
    final expiresAt = row['expires_at'] == null
        ? null
        : DateTime.tryParse(row['expires_at'] as String);

    var hasExpiredGrant = false;
    if (source == 'FREE_BASE') {
      final pastGrants = await _client
          .from('promotion_grants')
          .select('id,grant_status,expires_at')
          .eq('target_type', 'BRAND')
          .eq('target_id', brandId)
          .inFilter('grant_status', ['EXPIRED', 'REVOKED'])
          .limit(1);
      hasExpiredGrant = pastGrants.isNotEmpty;
    }

    return BrandEntitlementStatus(
      brandId: brandId,
      source: source,
      portfolioUsed: (usage['portfolio_published'] as num?)?.toInt() ?? 0,
      portfolioMax: (limits['portfolio_published_max'] as num?)?.toInt() ?? 0,
      branchesUsed: (usage['branches'] as num?)?.toInt() ?? 0,
      branchesMax: (limits['branches_max'] as num?)?.toInt() ?? 0,
      managersUsed: (usage['managers'] as num?)?.toInt() ?? 0,
      managersMax: (limits['managers_max'] as num?)?.toInt() ?? 0,
      castingsUsed:
          (usage['castings_published_this_month'] as num?)?.toInt() ?? 0,
      castingsMax:
          (limits['castings_published_per_month'] as num?)?.toInt() ?? 0,
      insightsLevel: limits['insights_level'] as String? ?? 'BASIC',
      expiresAt: expiresAt,
      hasExpiredGrant: hasExpiredGrant,
    );
  }
}
