import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:beauty/features/legal/domain/legal_document.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract interface class LegalDocumentsRepository {
  Future<OnboardingLegalBundle?> fetchLatestOnboardingDocuments({
    String locale = 'ar',
  });

  Future<LegalDocument?> fetchLatestDocument(
    LegalDocType docType, {
    String locale = 'ar',
  });
}

final legalDocumentsRepositoryProvider = Provider<LegalDocumentsRepository>(
  (ref) => SupabaseLegalDocumentsRepository(ref.watch(supabaseClientProvider)),
);

final class SupabaseLegalDocumentsRepository
    implements LegalDocumentsRepository {
  const SupabaseLegalDocumentsRepository(this._client);

  final SupabaseClient _client;

  @override
  Future<OnboardingLegalBundle?> fetchLatestOnboardingDocuments({
    String locale = 'ar',
  }) async {
    final rows = await _client
        .from('v_public_legal_documents')
        .select('id, doc_type, version, locale, body_md, status, published_at')
        .eq('locale', locale)
        .inFilter('doc_type', [
          LegalDocType.terms.apiValue,
          LegalDocType.privacy.apiValue,
        ])
        .order('version', ascending: false);

    LegalDocument? terms;
    LegalDocument? privacy;
    for (final raw in rows) {
      final doc = LegalDocument.fromRow(Map<String, dynamic>.from(raw));
      if (doc.docType == LegalDocType.terms && terms == null) {
        terms = doc;
      } else if (doc.docType == LegalDocType.privacy && privacy == null) {
        privacy = doc;
      }
      if (terms != null && privacy != null) break;
    }
    if (terms == null || privacy == null) return null;
    return OnboardingLegalBundle(terms: terms, privacy: privacy);
  }

  @override
  Future<LegalDocument?> fetchLatestDocument(
    LegalDocType docType, {
    String locale = 'ar',
  }) async {
    final rows = await _client
        .from('v_public_legal_documents')
        .select('id, doc_type, version, locale, body_md, status, published_at')
        .eq('locale', locale)
        .eq('doc_type', docType.apiValue)
        .order('version', ascending: false)
        .limit(1);
    if (rows.isEmpty) return null;
    return LegalDocument.fromRow(Map<String, dynamic>.from(rows.first));
  }
}
