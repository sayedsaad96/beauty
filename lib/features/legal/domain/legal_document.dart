enum LegalDocType {
  terms('TERMS'),
  privacy('PRIVACY'),
  contentPolicy('CONTENT_POLICY'),
  collaborationTerms('COLLABORATION_TERMS'),
  homeVisitSafety('HOME_VISIT_SAFETY'),
  rightsDeclaration('RIGHTS_DECLARATION');

  const LegalDocType(this.apiValue);

  final String apiValue;

  static LegalDocType? fromApi(String? value) {
    for (final item in values) {
      if (item.apiValue == value) return item;
    }
    return null;
  }
}

class LegalDocument {
  const LegalDocument({
    required this.id,
    required this.docType,
    required this.version,
    required this.locale,
    required this.bodyMd,
    required this.publishedAt,
  });

  final String id;
  final LegalDocType docType;
  final int version;
  final String locale;
  final String bodyMd;
  final DateTime publishedAt;

  factory LegalDocument.fromRow(Map<String, dynamic> row) {
    final docType = LegalDocType.fromApi(row['doc_type'] as String?);
    if (docType == null) {
      throw const FormatException('Unknown legal document type');
    }
    return LegalDocument(
      id: row['id'] as String,
      docType: docType,
      version: (row['version'] as num).toInt(),
      locale: row['locale'] as String,
      bodyMd: row['body_md'] as String,
      publishedAt: DateTime.parse(row['published_at'] as String).toUtc(),
    );
  }
}

class OnboardingLegalBundle {
  const OnboardingLegalBundle({required this.terms, required this.privacy});

  final LegalDocument terms;
  final LegalDocument privacy;
}
