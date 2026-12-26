import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

abstract interface class PromotedCastingRepository {
  Future<Result<String, CommandError>> promoteCasting({
    required String castingId,
    DateTime? startsAt,
    DateTime? endsAt,
    required String intentId,
  });
}

class SupabasePromotedCastingRepository implements PromotedCastingRepository {
  const SupabasePromotedCastingRepository(this._ref);

  final Ref _ref;

  @override
  Future<Result<String, CommandError>> promoteCasting({
    required String castingId,
    DateTime? startsAt,
    DateTime? endsAt,
    required String intentId,
  }) async {
    final payload = <String, Object?>{
      if (startsAt != null) 'starts_at': startsAt.toUtc().toIso8601String(),
      if (endsAt != null) 'ends_at': endsAt.toUtc().toIso8601String(),
    };
    final res = await _ref
        .read(commandClientProvider)
        .send(
          'casting.promote',
          payload,
          aggregateId: castingId,
          intentId: intentId,
        );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.state);
  }
}

final promotedCastingRepositoryProvider = Provider<PromotedCastingRepository?>((
  ref,
) {
  try {
    ref.watch(supabaseClientProvider);
    return SupabasePromotedCastingRepository(ref);
  } catch (_) {
    return null;
  }
});
