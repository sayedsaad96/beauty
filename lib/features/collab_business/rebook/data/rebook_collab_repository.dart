import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class RebookCollabSeed {
  const RebookCollabSeed({
    required this.agreementId,
    required this.version,
    required this.defaultStartsAt,
    required this.defaultEndsAt,
  });

  final String agreementId;
  final int version;
  final DateTime defaultStartsAt;
  final DateTime defaultEndsAt;
}

abstract interface class RebookCollabRepository {
  Future<RebookCollabSeed> fetchSeed(String agreementId);

  Future<Result<String, CommandError>> sendRebookInvite({
    required String agreementId,
    required int expectedVersion,
    required DateTime startsAt,
    required DateTime endsAt,
    required String intentId,
  });
}

final rebookCollabRepositoryProvider = Provider<RebookCollabRepository>(
  (ref) =>
      SupabaseRebookCollabRepository(ref.watch(supabaseClientProvider), ref),
);

final class SupabaseRebookCollabRepository implements RebookCollabRepository {
  SupabaseRebookCollabRepository(this._client, this._ref);

  final SupabaseClient _client;
  final Ref _ref;

  @override
  Future<RebookCollabSeed> fetchSeed(String agreementId) async {
    final row = await _client
        .from('v_brand_session_agreements')
        .select('id,version')
        .eq('id', agreementId)
        .single();
    final start = DateTime.now().toUtc().add(const Duration(days: 7));
    return RebookCollabSeed(
      agreementId: row['id'] as String? ?? agreementId,
      version: (row['version'] as num?)?.toInt() ?? 1,
      defaultStartsAt: start,
      defaultEndsAt: start.add(const Duration(hours: 3)),
    );
  }

  @override
  Future<Result<String, CommandError>> sendRebookInvite({
    required String agreementId,
    required int expectedVersion,
    required DateTime startsAt,
    required DateTime endsAt,
    required String intentId,
  }) async {
    String fmt(DateTime dt) =>
        '${dt.toUtc().toIso8601String().split('.').first}Z';
    final res = await _ref
        .read(commandClientProvider)
        .send(
          'retention.rebookCollaboration',
          {'starts_at': fmt(startsAt), 'ends_at': fmt(endsAt)},
          aggregateId: agreementId,
          expectedVersion: expectedVersion,
          intentId: intentId,
        );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.entityId);
  }
}
