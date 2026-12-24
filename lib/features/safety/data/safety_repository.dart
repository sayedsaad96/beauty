import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:beauty/features/safety/domain/safety_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract interface class SafetyRepository {
  Future<Result<String, CommandError>> submitReport({
    required String targetType,
    required String targetId,
    required String reasonCode,
    String? note,
    required String intentId,
  });

  Future<Result<String, CommandError>> block({
    required String targetType,
    required String targetId,
    required String intentId,
  });

  Future<Result<String, CommandError>> unblock({
    required String targetType,
    required String targetId,
    required String intentId,
  });

  Future<Result<String, CommandError>> submitAppeal({
    required String decisionId,
    required String note,
    required String intentId,
  });

  Future<List<MyReportItem>> fetchMyReports();

  Future<List<MyDecisionItem>> fetchMyDecisions();

  Future<List<BlockedUserItem>> fetchBlockedUsers();
}

final safetyRepositoryProvider = Provider<SafetyRepository>(
  (ref) => SupabaseSafetyRepository(ref.watch(supabaseClientProvider), ref),
);

final class SupabaseSafetyRepository implements SafetyRepository {
  SupabaseSafetyRepository(this._client, this._ref);

  final SupabaseClient _client;
  final Ref _ref;

  @override
  Future<Result<String, CommandError>> submitReport({
    required String targetType,
    required String targetId,
    required String reasonCode,
    String? note,
    required String intentId,
  }) async {
    final trimmed = note?.trim();
    final res = await _ref
        .read(commandClientProvider)
        .send(
          'safety.report',
          {
            'target_type': targetType,
            'reason_code': reasonCode,
            if (trimmed != null && trimmed.isNotEmpty) 'note': trimmed,
          },
          aggregateId: targetId,
          intentId: intentId,
        );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.state);
  }

  @override
  Future<Result<String, CommandError>> block({
    required String targetType,
    required String targetId,
    required String intentId,
  }) async {
    final res = await _ref
        .read(commandClientProvider)
        .send(
          'safety.block',
          {'target_type': targetType},
          aggregateId: targetId,
          intentId: intentId,
        );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.state);
  }

  @override
  Future<Result<String, CommandError>> unblock({
    required String targetType,
    required String targetId,
    required String intentId,
  }) async {
    final res = await _ref
        .read(commandClientProvider)
        .send(
          'safety.unblock',
          {'target_type': targetType},
          aggregateId: targetId,
          intentId: intentId,
        );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.state);
  }

  @override
  Future<Result<String, CommandError>> submitAppeal({
    required String decisionId,
    required String note,
    required String intentId,
  }) async {
    final res = await _ref
        .read(commandClientProvider)
        .send(
          'safety.appeal',
          {'note': note.trim()},
          aggregateId: decisionId,
          intentId: intentId,
        );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.state);
  }

  @override
  Future<List<MyReportItem>> fetchMyReports() async {
    final rows = await _client
        .from('v_my_reports')
        .select('id,report_status,created_at')
        .order('created_at', ascending: false);
    return rows
        .map(
          (r) => MyReportItem(
            id: r['id'] as String? ?? '',
            status: r['report_status'] as String? ?? 'SUBMITTED',
            createdAt:
                DateTime.tryParse(r['created_at'] as String? ?? '')?.toUtc() ??
                DateTime.now().toUtc(),
          ),
        )
        .toList(growable: false);
  }

  @override
  Future<List<MyDecisionItem>> fetchMyDecisions() async {
    final rows = await _client
        .from('v_my_moderation_decisions')
        .select('id,case_code,decision_code,decision_reason,decided_at')
        .order('decided_at', ascending: false);
    return rows
        .map(
          (r) => MyDecisionItem(
            id: r['id'] as String? ?? '',
            caseCode: r['case_code'] as String? ?? '',
            decisionCode: r['decision_code'] as String? ?? '',
            decisionReason: r['decision_reason'] as String?,
            decidedAt: DateTime.tryParse(r['decided_at'] as String? ?? '')
                ?.toUtc(),
          ),
        )
        .toList(growable: false);
  }

  @override
  Future<List<BlockedUserItem>> fetchBlockedUsers() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return const [];
    final rows = await _client
        .from('user_blocks')
        .select('blocked_user_id,created_at')
        .eq('blocker_user_id', userId)
        .order('created_at', ascending: false);
    return rows
        .map(
          (r) => BlockedUserItem(
            blockedUserId: r['blocked_user_id'] as String? ?? '',
            createdAt:
                DateTime.tryParse(r['created_at'] as String? ?? '')?.toUtc() ??
                DateTime.now().toUtc(),
          ),
        )
        .toList(growable: false);
  }
}
