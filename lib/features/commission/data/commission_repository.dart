import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/flags/feature_flags.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:beauty/features/commission/domain/commission_eligibility.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract interface class CommissionRepository {
  Future<List<CommissionEntry>> fetchEntries();

  Future<Result<String, CommandError>> openDispute({
    required String ledgerId,
    required String reasonText,
    required String intentId,
  });
}

List<CommissionEntry> mapFeeLedgerRows(List<Map<String, dynamic>> rows) => rows
    .map((row) {
      final policyVersion = row['fee_policy_version'] as String? ?? '';
      final status = row['ledger_status'] as String? ?? 'RECORDED';
      final bookingId = row['booking_id'] as String? ?? '';
      return CommissionEntry(
        id: row['id'] as String,
        bookingCode: bookingId,
        bookingOrigin: 'MARKETPLACE_DISCOVERY',
        customerRelationship: 'NEW',
        attributionConfidence: 'HIGH',
        acceptedFeePolicyVersion: policyVersion.isNotEmpty,
        disputed: status == 'DISPUTED',
        feeAmountEgp: (row['fee_amount_egp'] as num?)?.toDouble(),
        ledgerStatus: status,
      );
    })
    .toList(growable: false);

class SupabaseCommissionRepository implements CommissionRepository {
  const SupabaseCommissionRepository(this._ref, this._client);

  final Ref _ref;
  final SupabaseClient _client;

  @override
  Future<List<CommissionEntry>> fetchEntries() async {
    final rows = await _client
        .from('v_my_fee_ledger')
        .select(
          'id,brand_id,booking_id,fee_policy_version,fee_amount_egp,ledger_status,created_at',
        )
        .order('created_at', ascending: false);
    return mapFeeLedgerRows(
      rows.map((r) => Map<String, dynamic>.from(r)).toList(growable: false),
    );
  }

  @override
  Future<Result<String, CommandError>> openDispute({
    required String ledgerId,
    required String reasonText,
    required String intentId,
  }) async {
    final res = await _ref
        .read(commandClientProvider)
        .send(
          'commission.openDispute',
          {'reason_text': reasonText.trim()},
          aggregateId: ledgerId,
          intentId: intentId,
        );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.state);
  }
}

final commissionRepositoryProvider = Provider<CommissionRepository?>((ref) {
  try {
    return SupabaseCommissionRepository(ref, ref.watch(supabaseClientProvider));
  } catch (_) {
    return null;
  }
});

final commissionEntriesAsyncProvider = FutureProvider<List<CommissionEntry>>((
  ref,
) async {
  final enabled = ref
      .watch(featureFlagsProvider)
      .value
      .isEnabled('MARKETPLACE_COMMISSION');
  if (!enabled) return const [];
  final provided = ref.watch(commissionEntriesProvider);
  if (provided.isNotEmpty) return provided;
  final repo = ref.watch(commissionRepositoryProvider);
  if (repo == null) return const [];
  return repo.fetchEntries();
});
