import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:beauty/features/team/domain/team_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract interface class TeamRepository {
  Future<TeamOverview> fetchTeam(String brandId);

  Future<Result<String, CommandError>> inviteMember({
    required String brandId,
    required String intentId,
  });

  Future<Result<int, CommandError>> setMemberAccess({
    required String brandId,
    required String membershipId,
    required String branchId,
    required List<String> permissions,
    required String intentId,
  });

  Future<Result<int, CommandError>> revokeMember({
    required String brandId,
    required String membershipId,
    required String intentId,
  });
}

final teamRepositoryProvider = Provider<TeamRepository>(
  (ref) => SupabaseTeamRepository(ref, ref.watch(supabaseClientProvider)),
);

class SupabaseTeamRepository implements TeamRepository {
  SupabaseTeamRepository(this._ref, this._client);

  final Ref _ref;
  final SupabaseClient _client;

  @override
  Future<TeamOverview> fetchTeam(String brandId) async {
    final uid = _client.auth.currentUser?.id;
    final memberRows = await _client
        .from('brand_memberships')
        .select(
          'id,brand_id,user_id,member_role,status,invite_expires_at,accepted_at',
        )
        .eq('brand_id', brandId)
        .order('created_at');

    final isOwner = memberRows.any(
      (r) =>
          r['user_id'] == uid &&
          r['member_role'] == 'OWNER' &&
          r['status'] == 'ACTIVE',
    );
    if (!isOwner) {
      return TeamOverview(
        brandId: brandId,
        isOwner: false,
        branches: const {},
        members: const [],
      );
    }

    final branchRows = await _client
        .from('branches')
        .select('id,name')
        .eq('brand_id', brandId)
        .order('name');
    final branches = <String, String>{
      for (final row in branchRows)
        row['id'] as String: row['name'] as String? ?? '',
    };

    final membershipIds = memberRows
        .map((r) => r['id'] as String)
        .toList(growable: false);
    final permRows = membershipIds.isEmpty
        ? <dynamic>[]
        : await _client
              .from('branch_permissions')
              .select('membership_id,branch_id,permission')
              .inFilter('membership_id', membershipIds);

    final permsByMember = <String, Map<String, Set<String>>>{};
    for (final raw in permRows) {
      final row = raw as Map<String, dynamic>;
      final mid = row['membership_id'] as String;
      final bid = row['branch_id'] as String? ?? '';
      final perm = row['permission'] as String?;
      if (perm == null) continue;
      final memberMap = permsByMember.putIfAbsent(mid, () => {});
      memberMap.putIfAbsent(bid, () => <String>{}).add(perm);
    }

    final members = memberRows.map((row) {
      final id = row['id'] as String;
      return TeamMemberItem(
        membershipId: id,
        userId: row['user_id'] as String? ?? '',
        memberRole: row['member_role'] as String? ?? 'MANAGER',
        status: row['status'] as String? ?? 'INVITED',
        permissionsByBranch: permsByMember[id] ?? const {},
        inviteExpiresAt: row['invite_expires_at'] == null
            ? null
            : DateTime.tryParse(row['invite_expires_at'] as String),
        acceptedAt: row['accepted_at'] == null
            ? null
            : DateTime.tryParse(row['accepted_at'] as String),
      );
    }).toList();

    return TeamOverview(
      brandId: brandId,
      isOwner: true,
      branches: branches,
      members: members,
    );
  }

  @override
  Future<Result<String, CommandError>> inviteMember({
    required String brandId,
    required String intentId,
  }) async {
    final res = await _ref
        .read(commandClientProvider)
        .send(
          'brand.inviteMember',
          const <String, dynamic>{},
          aggregateId: brandId,
          intentId: intentId,
        );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.nextAction ?? '');
  }

  @override
  Future<Result<int, CommandError>> setMemberAccess({
    required String brandId,
    required String membershipId,
    required String branchId,
    required List<String> permissions,
    required String intentId,
  }) async {
    final res = await _ref
        .read(commandClientProvider)
        .send(
          'brand.setMemberAccess',
          {
            'membership_id': membershipId,
            'branch_id': branchId,
            'permissions': permissions,
          },
          aggregateId: brandId,
          intentId: intentId,
        );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.version);
  }

  @override
  Future<Result<int, CommandError>> revokeMember({
    required String brandId,
    required String membershipId,
    required String intentId,
  }) async {
    final res = await _ref
        .read(commandClientProvider)
        .send(
          'brand.revokeMember',
          {'membership_id': membershipId},
          aggregateId: brandId,
          intentId: intentId,
        );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.version);
  }
}
