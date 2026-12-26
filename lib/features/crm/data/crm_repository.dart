import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:beauty/features/crm/bulk_import/domain/crm_csv_validator.dart';
import 'package:beauty/features/crm/domain/crm_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract interface class CrmRepository {
  Future<List<CrmCustomerItem>> fetchCustomers(String brandId, {String? query});
  Future<CrmCustomerDetailData?> fetchCustomerDetail(
    String brandId,
    String customerId,
  );
  Future<Result<String, CommandError>> upsertCustomer({
    required String brandId,
    String? customerId,
    int? expectedVersion,
    required String displayName,
    String? phoneE164,
    required String intentId,
  });
  Future<Result<String, CommandError>> addNote({
    required String brandId,
    required String customerId,
    required int expectedVersion,
    required String branchId,
    required String body,
    required String intentId,
  });
  Future<Result<String, CommandError>> recordConsent({
    required String brandId,
    required String customerId,
    required int expectedVersion,
    required String consentType,
    required bool granted,
    required String intentId,
  });
  Future<Result<String, CommandError>> eraseCustomer({
    required String brandId,
    required String customerId,
    required int expectedVersion,
    required String intentId,
  });
  Future<Result<String, CommandError>> importCsvBatch({
    required String brandId,
    required bool purposeNoticeAcked,
    required List<CrmCsvRow> rows,
    required String intentId,
  });
  Future<Result<String, CommandError>> confirmAccountLink({
    required String linkRequestId,
    required bool consentGranted,
    required String intentId,
  });
  Future<List<Map<String, dynamic>>> fetchAccountLinkRequests(
    String brandId,
  ) async => const [];
}

final crmRepositoryProvider = Provider<CrmRepository>(
  (ref) => SupabaseCrmRepository(ref, ref.watch(supabaseClientProvider)),
);

class SupabaseCrmRepository implements CrmRepository {
  SupabaseCrmRepository(this._ref, this._client);

  final Ref _ref;
  final SupabaseClient _client;

  @override
  Future<List<CrmCustomerItem>> fetchCustomers(
    String brandId, {
    String? query,
  }) async {
    final rows = await _client
        .from('v_brand_customers')
        .select('id,brand_id,display_name,phone_e164,version,erased_at')
        .eq('brand_id', brandId)
        .order('created_at', ascending: false);
    final q = (query ?? '').trim().toLowerCase();
    return rows
        .map(
          (r) => CrmCustomerItem(
            id: r['id'] as String,
            brandId: r['brand_id'] as String,
            displayName: r['display_name'] as String? ?? '',
            phoneE164: r['phone_e164'] as String?,
            version: (r['version'] as num?)?.toInt() ?? 1,
            erasedAt: r['erased_at'] == null
                ? null
                : DateTime.tryParse(r['erased_at'] as String),
          ),
        )
        .where((c) => q.isEmpty || c.displayName.toLowerCase().contains(q))
        .toList();
  }

  @override
  Future<CrmCustomerDetailData?> fetchCustomerDetail(
    String brandId,
    String customerId,
  ) async {
    final rows = await _client
        .from('v_brand_customers')
        .select('id,brand_id,display_name,phone_e164,version,erased_at')
        .eq('brand_id', brandId)
        .eq('id', customerId)
        .limit(1);
    if (rows.isEmpty) return null;
    final r = rows.first;
    final customer = CrmCustomerItem(
      id: r['id'] as String,
      brandId: brandId,
      displayName: r['display_name'] as String? ?? '',
      phoneE164: r['phone_e164'] as String?,
      version: (r['version'] as num?)?.toInt() ?? 1,
      erasedAt: r['erased_at'] == null
          ? null
          : DateTime.tryParse(r['erased_at'] as String),
    );

    final noteRows = await _client
        .from('brand_customer_notes')
        .select('id,branch_id,body,created_at')
        .eq('brand_id', brandId)
        .eq('brand_customer_id', customerId)
        .order('created_at', ascending: false);
    final consentRows = await _client
        .from('customer_consents')
        .select('id,consent_type,granted,recorded_at')
        .eq('brand_id', brandId)
        .eq('brand_customer_id', customerId)
        .order('recorded_at', ascending: false);
    final bookingRows = await _client
        .from('v_brand_bookings')
        .select('code')
        .eq('brand_id', brandId)
        .eq('brand_customer_id', customerId)
        .order('scheduled_start_at', ascending: false);
    final branchRows = await _client
        .from('branches')
        .select('id,name')
        .eq('brand_id', brandId);

    return CrmCustomerDetailData(
      customer: customer,
      notes: noteRows
          .map(
            (n) => CrmCustomerNote(
              id: n['id'] as String,
              branchId: n['branch_id'] as String,
              body: n['body'] as String? ?? '',
              createdAt: DateTime.parse(n['created_at'] as String),
            ),
          )
          .toList(),
      consents: consentRows
          .map(
            (c) => CrmCustomerConsent(
              id: c['id'] as String,
              consentType: c['consent_type'] as String? ?? '',
              granted: c['granted'] == true,
              recordedAt: DateTime.parse(c['recorded_at'] as String),
            ),
          )
          .toList(),
      bookingCodes: bookingRows.map((b) => b['code'] as String? ?? '').toList(),
      branches: {
        for (final b in branchRows)
          b['id'] as String: b['name'] as String? ?? '',
      },
      canViewContact: customer.phoneE164 != null,
    );
  }

  @override
  Future<Result<String, CommandError>> upsertCustomer({
    required String brandId,
    String? customerId,
    int? expectedVersion,
    required String displayName,
    String? phoneE164,
    required String intentId,
  }) async {
    final res = await _ref
        .read(commandClientProvider)
        .send(
          'crm.upsertCustomer',
          {
            'brand_id': brandId,
            'display_name': displayName.trim(),
            'phone_e164': phoneE164,
          },
          aggregateId: customerId,
          expectedVersion: expectedVersion,
          intentId: intentId,
        );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.entityId);
  }

  @override
  Future<Result<String, CommandError>> addNote({
    required String brandId,
    required String customerId,
    required int expectedVersion,
    required String branchId,
    required String body,
    required String intentId,
  }) async {
    final res = await _ref
        .read(commandClientProvider)
        .send(
          'crm.addNote',
          {'brand_id': brandId, 'branch_id': branchId, 'body': body.trim()},
          aggregateId: customerId,
          expectedVersion: expectedVersion,
          intentId: intentId,
        );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.entityId);
  }

  @override
  Future<Result<String, CommandError>> recordConsent({
    required String brandId,
    required String customerId,
    required int expectedVersion,
    required String consentType,
    required bool granted,
    required String intentId,
  }) async {
    final res = await _ref
        .read(commandClientProvider)
        .send(
          'crm.recordConsent',
          {
            'brand_id': brandId,
            'consent_type': consentType,
            'granted': granted,
          },
          aggregateId: customerId,
          expectedVersion: expectedVersion,
          intentId: intentId,
        );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.entityId);
  }

  @override
  Future<Result<String, CommandError>> eraseCustomer({
    required String brandId,
    required String customerId,
    required int expectedVersion,
    required String intentId,
  }) async {
    final res = await _ref
        .read(commandClientProvider)
        .send(
          'crm.eraseCustomer',
          {'brand_id': brandId},
          aggregateId: customerId,
          expectedVersion: expectedVersion,
          intentId: intentId,
        );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.state);
  }

  @override
  Future<Result<String, CommandError>> importCsvBatch({
    required String brandId,
    required bool purposeNoticeAcked,
    required List<CrmCsvRow> rows,
    required String intentId,
  }) async {
    final res = await _ref
        .read(commandClientProvider)
        .send(
          'crm.importBatch',
          {
            'purpose_notice_acked': purposeNoticeAcked,
            'rows': rows
                .map(
                  (r) => {
                    'display_name': r.displayName,
                    'phone_e164': r.phoneE164,
                  },
                )
                .toList(growable: false),
          },
          aggregateId: brandId,
          intentId: intentId,
        );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.state);
  }

  @override
  Future<Result<String, CommandError>> confirmAccountLink({
    required String linkRequestId,
    required bool consentGranted,
    required String intentId,
  }) async {
    final res = await _ref
        .read(commandClientProvider)
        .send(
          'crm.confirmAccountLink',
          {'consent_granted': consentGranted},
          aggregateId: linkRequestId,
          intentId: intentId,
        );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.state);
  }

  @override
  Future<List<Map<String, dynamic>>> fetchAccountLinkRequests(
    String brandId,
  ) async {
    try {
      final rows = await _client
          .from('v_brand_crm_account_link_requests')
          .select(
            'id,brand_id,brand_customer_id,client_user_id,initiated_by,otp_verified_at,consent_granted,link_status,created_at',
          )
          .eq('brand_id', brandId)
          .order('created_at', ascending: false);
      return rows
          .map((r) => Map<String, dynamic>.from(r))
          .toList(growable: false);
    } catch (_) {
      return const [];
    }
  }
}
