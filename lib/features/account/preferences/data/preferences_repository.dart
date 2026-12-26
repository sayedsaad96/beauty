import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:beauty/features/legal/data/legal_documents_repository.dart';
import 'package:beauty/features/legal/domain/legal_document.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class EngagementPreferencesData {
  const EngagementPreferencesData({
    required this.version,
    this.collaborationOperational = true,
    this.rebookRemindersOptIn = false,
    this.marketingOptIn = false,
    this.quietHoursStart,
    this.quietHoursEnd,
    this.weeklyMarketingCap,
    this.analyticsEnabled = false,
    this.privacyDocId,
    this.privacyDocLoadFailed = false,
  });

  final int version;
  final bool collaborationOperational;
  final bool rebookRemindersOptIn;
  final bool marketingOptIn;
  final String? quietHoursStart;
  final String? quietHoursEnd;
  final int? weeklyMarketingCap;
  final bool analyticsEnabled;
  final String? privacyDocId;
  final bool privacyDocLoadFailed;

  bool get quietHoursEnabled =>
      quietHoursStart != null && quietHoursEnd != null;
}

abstract interface class PreferencesRepository {
  Future<EngagementPreferencesData> fetchPreferences({String locale = 'ar'});

  Future<Result<int, CommandError>> updatePreferences({
    required EngagementPreferencesData data,
    required String intentId,
  });
}

final preferencesRepositoryProvider = Provider<PreferencesRepository>(
  (ref) =>
      SupabasePreferencesRepository(ref.watch(supabaseClientProvider), ref),
);

final class SupabasePreferencesRepository implements PreferencesRepository {
  SupabasePreferencesRepository(this._client, this._ref);

  final SupabaseClient _client;
  final Ref _ref;

  @override
  Future<EngagementPreferencesData> fetchPreferences({
    String locale = 'ar',
  }) async {
    final userId = _client.auth.currentUser?.id ?? '';
    final row = await _client
        .from('engagement_preferences')
        .select('*')
        .eq('user_id', userId)
        .single();
    String? privacyDocId;
    var privacyDocLoadFailed = false;
    try {
      final doc = await _ref
          .read(legalDocumentsRepositoryProvider)
          .fetchLatestDocument(LegalDocType.privacy, locale: locale);
      privacyDocId = doc?.id;
    } catch (_) {
      privacyDocLoadFailed = true;
    }
    final consentRows = await _client
        .from('user_consents')
        .select('granted,revoked_at')
        .eq('user_id', userId)
        .eq('consent_type', 'ANALYTICS')
        .isFilter('revoked_at', null)
        .limit(1);
    final analyticsEnabled =
        consentRows.isNotEmpty && consentRows.first['granted'] == true;

    String? trimHhMm(Object? raw) {
      final s = raw as String?;
      if (s == null || s.length < 5) return null;
      return s.substring(0, 5);
    }

    return EngagementPreferencesData(
      version: (row['version'] as num?)?.toInt() ?? 1,
      collaborationOperational: row['collaboration_operational'] != false,
      rebookRemindersOptIn: row['rebook_reminders_opt_in'] == true,
      marketingOptIn: row['marketing_opt_in'] == true,
      quietHoursStart: trimHhMm(row['quiet_hours_start']),
      quietHoursEnd: trimHhMm(row['quiet_hours_end']),
      weeklyMarketingCap: (row['weekly_marketing_cap'] as num?)?.toInt(),
      analyticsEnabled: analyticsEnabled,
      privacyDocId: privacyDocId,
      privacyDocLoadFailed: privacyDocLoadFailed,
    );
  }

  @override
  Future<Result<int, CommandError>> updatePreferences({
    required EngagementPreferencesData data,
    required String intentId,
  }) async {
    final payload = <String, dynamic>{
      'booking_transactional': true,
      'safety_alerts': true,
      'collaboration_operational': data.collaborationOperational,
      'rebook_reminders_opt_in': data.rebookRemindersOptIn,
      'marketing_opt_in': data.marketingOptIn,
      'quiet_hours_start': data.quietHoursEnabled ? data.quietHoursStart : null,
      'quiet_hours_end': data.quietHoursEnabled ? data.quietHoursEnd : null,
      'weekly_marketing_cap': data.weeklyMarketingCap,
      if (data.analyticsEnabled && data.privacyDocId != null)
        'analytics': {'enabled': true, 'legal_document_id': data.privacyDocId}
      else if (!data.analyticsEnabled)
        'analytics': {'enabled': false},
    };
    final res = await _ref
        .read(commandClientProvider)
        .send(
          'retention.updatePreferences',
          payload,
          expectedVersion: data.version,
          intentId: intentId,
        );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.version);
  }
}
