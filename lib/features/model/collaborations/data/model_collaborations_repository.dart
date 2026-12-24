import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ModelCollabSummary {
  const ModelCollabSummary({
    required this.agreementId,
    required this.sessionId,
    required this.status,
    required this.version,
    this.eligibilityState,
  });

  final String agreementId;
  final String sessionId;
  final String status;
  final int version;
  final String? eligibilityState;
}

class ModelBusySlotItem {
  const ModelBusySlotItem({
    required this.id,
    required this.agreementId,
    required this.periodText,
    required this.status,
  });

  final String id;
  final String agreementId;
  final String periodText;
  final String status;
}

class ModelCollabsOverview {
  const ModelCollabsOverview({
    required this.agreements,
    required this.busySlots,
    this.eligibilityState,
  });

  final List<ModelCollabSummary> agreements;
  final List<ModelBusySlotItem> busySlots;
  final String? eligibilityState;
}

abstract interface class ModelCollaborationsRepository {
  Future<ModelCollabsOverview> fetchOverview();
}

final modelCollaborationsRepositoryProvider =
    Provider<ModelCollaborationsRepository>(
      (ref) => SupabaseModelCollaborationsRepository(
        ref.watch(supabaseClientProvider),
      ),
    );

final class SupabaseModelCollaborationsRepository
    implements ModelCollaborationsRepository {
  SupabaseModelCollaborationsRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<ModelCollabsOverview> fetchOverview() async {
    final agRows = await _client
        .from('v_model_agreements')
        .select('id,session_id,agreement_status,version')
        .order('created_at', ascending: false);
    final slotRows = await _client
        .from('v_model_busy_slots')
        .select('id,agreement_id,period,status')
        .eq('status', 'ACTIVE');
    String? eligibility;
    try {
      final capRows = await _client
          .from('v_my_capabilities')
          .select('eligibility_state')
          .limit(1);
      if (capRows.isNotEmpty) {
        eligibility = capRows.first['eligibility_state'] as String?;
      }
    } catch (_) {
      eligibility = null;
    }

    return ModelCollabsOverview(
      agreements: agRows
          .map(
            (r) => ModelCollabSummary(
              agreementId: r['id'] as String? ?? '',
              sessionId: r['session_id'] as String? ?? '',
              status: r['agreement_status'] as String? ?? 'DRAFT',
              version: (r['version'] as num?)?.toInt() ?? 1,
              eligibilityState: eligibility,
            ),
          )
          .toList(growable: false),
      busySlots: slotRows
          .map(
            (r) => ModelBusySlotItem(
              id: r['id'] as String? ?? '',
              agreementId: r['agreement_id'] as String? ?? '',
              periodText: r['period']?.toString() ?? '',
              status: r['status'] as String? ?? 'ACTIVE',
            ),
          )
          .toList(growable: false),
      eligibilityState: eligibility,
    );
  }
}
