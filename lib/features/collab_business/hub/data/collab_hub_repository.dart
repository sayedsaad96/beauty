import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:beauty/features/collab_business/hub/domain/collab_hub_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract interface class CollabHubRepository {
  Future<CollabHubData> fetchHub(String brandId);

  Future<Result<String, CommandError>> requestProfessionalAccess({
    required String brandId,
    required int expectedVersion,
    required String intentId,
  });
}

final collabHubRepositoryProvider = Provider<CollabHubRepository>(
  (ref) => SupabaseCollabHubRepository(ref.watch(supabaseClientProvider), ref),
);

final class SupabaseCollabHubRepository implements CollabHubRepository {
  SupabaseCollabHubRepository(this._client, this._ref);

  final SupabaseClient _client;
  final Ref _ref;

  @override
  Future<CollabHubData> fetchHub(String brandId) async {
    final userId = _client.auth.currentUser?.id;
    var isOwner = false;
    var canViewDirectory = false;
    var canWriteCastings = false;
    var canSign = false;

    if (userId != null) {
      final membershipRows = await _client
          .from('brand_memberships')
          .select('id,member_role,status')
          .eq('brand_id', brandId)
          .eq('user_id', userId)
          .eq('status', 'ACTIVE')
          .limit(1);
      if (membershipRows.isNotEmpty) {
        final member = membershipRows.first;
        isOwner = member['member_role'] == 'OWNER';
        if (isOwner) {
          canViewDirectory = true;
          canWriteCastings = true;
          canSign = true;
        } else {
          final permRows = await _client
              .from('branch_permissions')
              .select('permission')
              .eq('membership_id', member['id'] as String);
          final perms = permRows
              .map((r) => r['permission'] as String?)
              .whereType<String>()
              .toSet();
          canViewDirectory = perms.contains('COLLAB_DIRECTORY_VIEW');
          canWriteCastings = perms.contains('COLLAB_CASTING_WRITE');
          canSign = perms.contains('SIGN_COLLABORATION');
        }
      }
    }

    final hasCollabAccess =
        isOwner || canViewDirectory || canWriteCastings || canSign;

    final brandRow = await _client
        .from('brands')
        .select('id,version,trust_status')
        .eq('id', brandId)
        .single();
    final trustStatus = brandRow['trust_status'] as String? ?? 'NOT_REQUESTED';
    final version = (brandRow['version'] as num?)?.toInt() ?? 1;

    if (!hasCollabAccess) {
      return CollabHubData(
        brandId: brandId,
        brandVersion: version,
        trustStatus: trustStatus,
        hasCollabAccess: false,
        isOwner: false,
      );
    }

    final checks = <BrandTrustCheckItem>[];
    if (trustStatus != 'ACTIVE') {
      try {
        final checkRows = await _client
            .from('brand_trust_checks')
            .select('check_type,result,checked_at')
            .eq('brand_id', brandId)
            .order('checked_at', ascending: false);
        final seen = <String>{};
        for (final row in checkRows) {
          final type = row['check_type'] as String? ?? '';
          if (type.isEmpty || !seen.add(type)) continue;
          checks.add(
            BrandTrustCheckItem(
              checkType: type,
              result: row['result'] as String? ?? 'PENDING',
              checkedAt: DateTime.tryParse(row['checked_at'] as String? ?? ''),
            ),
          );
        }
      } catch (_) {
        // Non-owners or RLS-restricted views keep checklist empty safely.
      }
      return CollabHubData(
        brandId: brandId,
        brandVersion: version,
        trustStatus: trustStatus,
        hasCollabAccess: true,
        isOwner: isOwner,
        canViewDirectory: canViewDirectory,
        canWriteCastings: canWriteCastings,
        canSign: canSign,
        checks: checks,
      );
    }

    var castingsCount = 0;
    var applicationsCount = 0;
    var sessionsCount = 0;
    try {
      final castingRows = await _client
          .from('v_brand_castings')
          .select('id,session_id')
          .eq('brand_id', brandId);
      castingsCount = castingRows.length;
      sessionsCount = castingRows.where((r) => r['session_id'] != null).length;
      final castingIds = castingRows
          .map((r) => r['id'] as String?)
          .whereType<String>()
          .toList(growable: false);
      if (castingIds.isNotEmpty) {
        final appRows = await _client
            .from('v_brand_casting_applications')
            .select('id')
            .inFilter('casting_id', castingIds);
        applicationsCount = appRows.length;
      }
    } catch (_) {
      // Keep counts zero when a specific permission hides one sub-view.
    }

    return CollabHubData(
      brandId: brandId,
      brandVersion: version,
      trustStatus: trustStatus,
      hasCollabAccess: true,
      isOwner: isOwner,
      canViewDirectory: canViewDirectory,
      canWriteCastings: canWriteCastings,
      canSign: canSign,
      castingsCount: castingsCount,
      applicationsCount: applicationsCount,
      sessionsCount: sessionsCount,
    );
  }

  @override
  Future<Result<String, CommandError>> requestProfessionalAccess({
    required String brandId,
    required int expectedVersion,
    required String intentId,
  }) async {
    final res = await _ref
        .read(commandClientProvider)
        .send(
          'brand.requestProfessionalAccess',
          const {},
          aggregateId: brandId,
          expectedVersion: expectedVersion,
          intentId: intentId,
        );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.state);
  }
}
