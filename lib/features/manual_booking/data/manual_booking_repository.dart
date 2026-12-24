import 'dart:convert';

import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:beauty/features/manual_booking/domain/manual_booking_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract interface class ManualBookingRepository {
  Future<ManualBookingSetupData> fetchSetup(String brandId);

  Future<Result<({List<String> slotStarts, String quoteHash}), CommandError>>
  previewSlot({
    required String branchId,
    required String branchServiceId,
    required int quantity,
    required String dateIso,
    required String intentId,
  });

  Future<Result<ManualBookingCreated, CommandError>> createManualBooking({
    required String branchId,
    required String branchServiceId,
    required int quantity,
    required String startAtUtc,
    required String quoteHash,
    required String externalChannel,
    String? customerId,
    String? displayName,
    String? phoneE164,
    required bool depositVerified,
    required String intentId,
  });
}

final manualBookingRepositoryProvider = Provider<ManualBookingRepository>(
  (ref) =>
      SupabaseManualBookingRepository(ref, ref.watch(supabaseClientProvider)),
);

class SupabaseManualBookingRepository implements ManualBookingRepository {
  SupabaseManualBookingRepository(this._ref, this._client);

  final Ref _ref;
  final SupabaseClient _client;

  @override
  Future<ManualBookingSetupData> fetchSetup(String brandId) async {
    final uid = _client.auth.currentUser?.id;
    final memRows = await _client
        .from('brand_memberships')
        .select('id,user_id,member_role')
        .eq('brand_id', brandId)
        .eq('status', 'ACTIVE');
    final myMem = memRows.where((r) => r['user_id'] == uid).firstOrNull;
    var canVerifyDeposit = myMem?['member_role'] == 'OWNER';
    if (!canVerifyDeposit && myMem != null) {
      final perms = await _client
          .from('branch_permissions')
          .select('permission')
          .eq('membership_id', myMem['id'] as String)
          .eq('permission', 'DEPOSITS_VERIFY');
      canVerifyDeposit = perms.isNotEmpty;
    }

    final branchRows = await _client
        .from('branches')
        .select('id,name')
        .eq('brand_id', brandId)
        .order('name');
    final branches = branchRows
        .map(
          (r) => ManualBookingBranch(
            id: r['id'] as String,
            name: r['name'] as String? ?? '',
          ),
        )
        .toList();

    final svcNames = <String, String>{};
    final sRows = await _client
        .from('services')
        .select('id,name')
        .eq('brand_id', brandId);
    for (final s in sRows) {
      svcNames[s['id'] as String] = s['name'] as String? ?? '';
    }
    final bsRows = await _client
        .from('branch_services')
        .select('id,branch_id,service_id')
        .eq('brand_id', brandId)
        .eq('is_active', true);
    final services = bsRows
        .map(
          (r) => ManualBookingService(
            branchServiceId: r['id'] as String,
            branchId: r['branch_id'] as String,
            name: svcNames[r['service_id']] ?? '',
          ),
        )
        .toList();

    final custRows = await _client
        .from('v_brand_customers')
        .select('id,display_name,erased_at')
        .eq('brand_id', brandId)
        .order('display_name');
    final customers = custRows
        .where((c) => c['erased_at'] == null)
        .map(
          (c) => ManualBookingCustomer(
            id: c['id'] as String,
            displayName: c['display_name'] as String? ?? '',
          ),
        )
        .toList();

    return ManualBookingSetupData(
      brandId: brandId,
      branches: branches,
      services: services,
      customers: customers,
      canVerifyDeposit: canVerifyDeposit,
    );
  }

  @override
  Future<Result<({List<String> slotStarts, String quoteHash}), CommandError>>
  previewSlot({
    required String branchId,
    required String branchServiceId,
    required int quantity,
    required String dateIso,
    required String intentId,
  }) async {
    final res = await _ref.read(commandClientProvider).send('booking.preview', {
      'branch_id': branchId,
      'date': dateIso,
      'location_mode': 'IN_BRANCH',
      'items': [
        {
          'branch_service_id': branchServiceId,
          'quantity': quantity,
          'execution_mode': 'PARALLEL',
          'schedule_group': 0,
        },
      ],
    }, intentId: intentId);
    if (!res.isSuccess) return Result.failure(res.error!);
    final decoded =
        jsonDecode(res.value!.nextAction ?? '{}') as Map<String, dynamic>;
    final rawSlots = decoded['slots'] as List? ?? const [];
    final starts = rawSlots
        .cast<Map<String, dynamic>>()
        .map((s) => s['start_at_utc'] as String)
        .toList();
    final quote = decoded['quote'] as Map<String, dynamic>? ?? const {};
    return Result.success((
      slotStarts: starts,
      quoteHash: quote['quote_hash'] as String? ?? '',
    ));
  }

  @override
  Future<Result<ManualBookingCreated, CommandError>> createManualBooking({
    required String branchId,
    required String branchServiceId,
    required int quantity,
    required String startAtUtc,
    required String quoteHash,
    required String externalChannel,
    String? customerId,
    String? displayName,
    String? phoneE164,
    required bool depositVerified,
    required String intentId,
  }) async {
    final manual = customerId != null && customerId.isNotEmpty
        ? <String, dynamic>{
            'external_channel': externalChannel,
            'customer_id': customerId,
            'deposit_verified': depositVerified,
          }
        : <String, dynamic>{
            'external_channel': externalChannel,
            'display_name': (displayName ?? '').trim(),
            'phone_e164': ?phoneE164,
            'deposit_verified': depositVerified,
          };
    final res = await _ref.read(commandClientProvider).send('booking.request', {
      'branch_id': branchId,
      'items': [
        {
          'branch_service_id': branchServiceId,
          'quantity': quantity,
          'execution_mode': 'PARALLEL',
          'schedule_group': 0,
        },
      ],
      'location_mode': 'IN_BRANCH',
      'start_at_utc': startAtUtc,
      'plan_kind': 'REQUESTED',
      'quote_hash': quoteHash,
      'manual': manual,
    }, intentId: intentId);
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(
      ManualBookingCreated(
        bookingId: res.value!.entityId,
        state: res.value!.state,
      ),
    );
  }
}
