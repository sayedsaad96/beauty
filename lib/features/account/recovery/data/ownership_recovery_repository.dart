import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class OwnershipRecoveryItem {
  const OwnershipRecoveryItem({
    required this.id,
    required this.brandId,
    required this.status,
    required this.createdAt,
  });

  final String id;
  final String brandId;
  final String status;
  final DateTime createdAt;
}

abstract interface class OwnershipRecoveryRepository {
  Future<List<OwnershipRecoveryItem>> fetchMyRequests();

  Future<Result<String, CommandError>> submitRequest({
    required String brandSlug,
    required String ownershipRef,
    required String previousControlRef,
    String? additionalRef,
    required String intentId,
  });
}

final ownershipRecoveryRepositoryProvider =
    Provider<OwnershipRecoveryRepository>(
      (ref) => SupabaseOwnershipRecoveryRepository(
        ref.watch(supabaseClientProvider),
        ref,
      ),
    );

final class SupabaseOwnershipRecoveryRepository
    implements OwnershipRecoveryRepository {
  SupabaseOwnershipRecoveryRepository(this._client, this._ref);

  final SupabaseClient _client;
  final Ref _ref;

  @override
  Future<List<OwnershipRecoveryItem>> fetchMyRequests() async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) return const [];
    final rows = await _client
        .from('brand_ownership_recovery_requests')
        .select('id,brand_id,status,created_at')
        .eq('requester_user_id', userId)
        .order('created_at', ascending: false);
    return rows
        .map(
          (r) => OwnershipRecoveryItem(
            id: r['id'] as String? ?? '',
            brandId: r['brand_id'] as String? ?? '',
            status: r['status'] as String? ?? 'SUBMITTED',
            createdAt:
                DateTime.tryParse(r['created_at'] as String? ?? '')?.toUtc() ??
                DateTime.now().toUtc(),
          ),
        )
        .toList(growable: false);
  }

  @override
  Future<Result<String, CommandError>> submitRequest({
    required String brandSlug,
    required String ownershipRef,
    required String previousControlRef,
    String? additionalRef,
    required String intentId,
  }) async {
    final refs = <Map<String, String>>[
      {'type': 'BRAND_OWNERSHIP', 'reference': ownershipRef.trim()},
      {
        'type': 'PREVIOUS_BRAND_CONTROL',
        'reference': previousControlRef.trim(),
      },
      if (additionalRef != null && additionalRef.trim().length >= 3)
        {'type': 'ADDITIONAL_REFERENCE', 'reference': additionalRef.trim()},
    ];
    final res = await _ref.read(commandClientProvider).send(
      'brand.requestOwnershipRecovery',
      {'brand_slug': brandSlug.trim().toLowerCase(), 'evidence_refs': refs},
      intentId: intentId,
    );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.state);
  }
}
