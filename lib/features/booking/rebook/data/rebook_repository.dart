import 'dart:convert';

import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:beauty/features/booking/rebook/domain/rebook_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

abstract interface class RebookRepository {
  Future<Result<RebookServiceDraft, CommandError>> buildRebookDraft({
    required String sourceType,
    required String sourceId,
    String? branchId,
    String? branchServiceId,
    required String intentId,
  });
}

final rebookRepositoryProvider = Provider<RebookRepository>(
  (ref) => SupabaseRebookRepository(ref),
);

class SupabaseRebookRepository implements RebookRepository {
  SupabaseRebookRepository(this._ref);

  final Ref _ref;

  @override
  Future<Result<RebookServiceDraft, CommandError>> buildRebookDraft({
    required String sourceType,
    required String sourceId,
    String? branchId,
    String? branchServiceId,
    required String intentId,
  }) async {
    final res = await _ref.read(commandClientProvider).send(
      'retention.rebookService',
      {
        'source_type': sourceType,
        'source_id': sourceId,
        'branch_id': ?branchId,
        'branch_service_id': ?branchServiceId,
      },
      intentId: intentId,
    );
    if (!res.isSuccess) return Result.failure(res.error!);
    final raw = res.value!.nextAction;
    if (raw == null || raw.isEmpty) {
      return Result.success(
        RebookServiceDraft(
          sourceType: sourceType,
          sourceId: sourceId,
          brandId: '',
          branchId: branchId,
          branchServiceId: branchServiceId,
        ),
      );
    }
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    final removed = (decoded['removed_services'] as List? ?? const [])
        .map((e) => e.toString())
        .toList();
    return Result.success(
      RebookServiceDraft(
        sourceType: sourceType,
        sourceId: sourceId,
        brandId: decoded['brand_id'] as String? ?? '',
        branchId: decoded['branch_id'] as String? ?? branchId,
        branchServiceId:
            decoded['branch_service_id'] as String? ?? branchServiceId,
        removedServices: removed,
      ),
    );
  }
}
