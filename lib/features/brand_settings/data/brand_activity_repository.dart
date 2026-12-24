import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class BrandActivityEntry {
  const BrandActivityEntry({
    required this.id,
    required this.actionCode,
    required this.targetType,
    required this.createdAt,
    this.actorName,
    this.targetId,
  });

  final String id;
  final String actionCode;
  final String targetType;
  final DateTime createdAt;
  final String? actorName;
  final String? targetId;
}

class BrandActivityData {
  const BrandActivityData({required this.isOwner, required this.entries});

  final bool isOwner;
  final List<BrandActivityEntry> entries;
}

abstract interface class BrandActivityRepository {
  Future<BrandActivityData> fetchActivity(String brandId);
}

final brandActivityRepositoryProvider = Provider<BrandActivityRepository>(
  (ref) => SupabaseBrandActivityRepository(ref.watch(supabaseClientProvider)),
);

class SupabaseBrandActivityRepository implements BrandActivityRepository {
  SupabaseBrandActivityRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<BrandActivityData> fetchActivity(String brandId) async {
    final uid = _client.auth.currentUser?.id;
    final memRows = await _client
        .from('brand_memberships')
        .select('user_id,member_role')
        .eq('brand_id', brandId)
        .eq('status', 'ACTIVE');
    final isOwner = memRows.any(
      (r) => r['user_id'] == uid && r['member_role'] == 'OWNER',
    );
    if (!isOwner) {
      return const BrandActivityData(isOwner: false, entries: []);
    }
    final rows = await _client
        .from('v_brand_activity')
        .select('id,actor_name,action_code,target_type,target_id,created_at')
        .eq('brand_id', brandId)
        .order('created_at', ascending: false)
        .limit(100);
    return BrandActivityData(
      isOwner: true,
      entries: rows
          .map(
            (r) => BrandActivityEntry(
              id: r['id'] as String,
              actorName: r['actor_name'] as String?,
              actionCode: r['action_code'] as String? ?? '',
              targetType: r['target_type'] as String? ?? '',
              targetId: r['target_id'] as String?,
              createdAt: DateTime.parse(r['created_at'] as String),
            ),
          )
          .toList(),
    );
  }
}
