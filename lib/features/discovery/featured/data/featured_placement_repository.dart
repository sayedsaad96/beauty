import 'package:beauty/core/flags/feature_flags.dart';
import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract interface class FeaturedPlacementRepository {
  Future<Set<String>> fetchActiveBrandIds();
}

Set<String> mapFeaturedPlacementBrandIds(List<Map<String, dynamic>> rows) =>
    rows
        .map((r) => r['brand_id'])
        .whereType<String>()
        .where((id) => id.isNotEmpty)
        .toSet();

class SupabaseFeaturedPlacementRepository
    implements FeaturedPlacementRepository {
  const SupabaseFeaturedPlacementRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<Set<String>> fetchActiveBrandIds() async {
    final rows = await _client
        .from('v_p1_featured_placements')
        .select('id,brand_id,slot_key,disclosure_label,starts_at,ends_at');
    return mapFeaturedPlacementBrandIds(
      rows.map((r) => Map<String, dynamic>.from(r)).toList(growable: false),
    );
  }
}

final featuredPlacementRepositoryProvider =
    Provider<FeaturedPlacementRepository?>((ref) {
      try {
        return SupabaseFeaturedPlacementRepository(
          ref.watch(supabaseClientProvider),
        );
      } catch (_) {
        return null;
      }
    });

final featuredBrandIdsProvider = FutureProvider<Set<String>>((ref) async {
  final enabled = ref
      .watch(featureFlagsProvider)
      .value
      .isEnabled('featured_placement');
  if (!enabled) return const {};
  final repo = ref.watch(featuredPlacementRepositoryProvider);
  if (repo == null) return const {};
  return repo.fetchActiveBrandIds();
});
