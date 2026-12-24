const canonicalRightsScopes = <String>[
  'PORTFOLIO',
  'SOCIAL_MEDIA',
  'PAID_ADVERTISING',
  'OTHER_COMMERCIAL',
];

class TermsRightEntry {
  const TermsRightEntry({
    required this.scope,
    required this.allowed,
    this.limits = const {},
  });

  final String scope;
  final bool allowed;
  final Map<String, dynamic> limits;

  TermsRightEntry copyWith({bool? allowed, Map<String, dynamic>? limits}) =>
      TermsRightEntry(
        scope: scope,
        allowed: allowed ?? this.allowed,
        limits: limits ?? this.limits,
      );

  Map<String, dynamic> toJson() => {
    'scope': scope,
    'allowed': allowed,
    'limits': limits,
  };

  factory TermsRightEntry.fromJson(Map<dynamic, dynamic> json) =>
      TermsRightEntry(
        scope: json['scope'] as String? ?? 'PORTFOLIO',
        allowed: json['allowed'] == true,
        limits: json['limits'] is Map<dynamic, dynamic>
            ? Map<String, dynamic>.from(json['limits'] as Map<dynamic, dynamic>)
            : const {},
      );
}

class TermsDeliverableEntry {
  const TermsDeliverableEntry({
    required this.type,
    required this.quantity,
    required this.owedBy,
    this.dueAt,
  });

  final String type;
  final int quantity;
  final String owedBy;
  final String? dueAt;

  Map<String, dynamic> toJson() => {
    'type': type.trim(),
    'quantity': quantity,
    'owed_by': owedBy,
    'due_at': dueAt,
  };

  factory TermsDeliverableEntry.fromJson(Map<dynamic, dynamic> json) =>
      TermsDeliverableEntry(
        type: json['type'] as String? ?? '',
        quantity: (json['quantity'] as num?)?.toInt() ?? 1,
        owedBy: json['owed_by'] as String? ?? 'BRAND',
        dueAt: json['due_at'] as String?,
      );
}

class CollaborationTermsDraft {
  const CollaborationTermsDraft({
    required this.startsAt,
    required this.endsAt,
    required this.venueType,
    required this.venueName,
    required this.venueAddressText,
    required this.compensationType,
    this.payer,
    this.payee,
    this.amount,
    this.currency = 'EGP',
    this.dueAt,
    this.deliverables = const [],
    this.brandResponsibilities = const [],
    this.modelResponsibilities = const [],
    this.rights = const [
      TermsRightEntry(scope: 'PORTFOLIO', allowed: true),
      TermsRightEntry(scope: 'SOCIAL_MEDIA', allowed: false),
      TermsRightEntry(scope: 'PAID_ADVERTISING', allowed: false),
      TermsRightEntry(scope: 'OTHER_COMMERCIAL', allowed: false),
    ],
  });

  final DateTime startsAt;
  final DateTime endsAt;
  final String venueType;
  final String venueName;
  final String venueAddressText;
  final String compensationType;
  final String? payer;
  final String? payee;
  final double? amount;
  final String? currency;
  final String? dueAt;
  final List<TermsDeliverableEntry> deliverables;
  final List<String> brandResponsibilities;
  final List<String> modelResponsibilities;
  final List<TermsRightEntry> rights;

  bool isValid() {
    if (!endsAt.isAfter(startsAt)) return false;
    if (venueName.trim().isEmpty || venueAddressText.trim().isEmpty) {
      return false;
    }
    if (compensationType == 'PAID' && (amount == null || amount! < 0)) {
      return false;
    }
    if (deliverables.any((d) => d.type.trim().isEmpty || d.quantity < 1)) {
      return false;
    }
    return true;
  }

  Map<String, dynamic> toJson() => {
    'model_window': {
      'starts_at': startsAt.toUtc().toIso8601String(),
      'ends_at': endsAt.toUtc().toIso8601String(),
    },
    'venue': {
      'type': venueType,
      'name': venueName.trim(),
      'address_text': venueAddressText.trim(),
    },
    'compensation': {
      'type': compensationType,
      'payer': compensationType == 'TFP' ? null : (payer ?? 'BRAND'),
      'payee': compensationType == 'TFP' ? null : (payee ?? 'MODEL'),
      'amount': compensationType == 'TFP' ? null : amount,
      'currency': compensationType == 'TFP' ? null : (currency ?? 'EGP'),
      'due_at': dueAt,
    },
    'deliverables': deliverables.map((d) => d.toJson()).toList(growable: false),
    'responsibilities': {
      'brand': brandResponsibilities
          .where((s) => s.trim().isNotEmpty)
          .toList(growable: false),
      'model': modelResponsibilities
          .where((s) => s.trim().isNotEmpty)
          .toList(growable: false),
    },
    'rights': _normalizedRights()
        .map((r) => r.toJson())
        .toList(growable: false),
  };

  List<TermsRightEntry> _normalizedRights() {
    final byScope = {for (final r in rights) r.scope: r};
    return canonicalRightsScopes
        .map((s) => byScope[s] ?? TermsRightEntry(scope: s, allowed: false))
        .toList(growable: false);
  }

  factory CollaborationTermsDraft.fromJson(Map<dynamic, dynamic> json) {
    final window = json['model_window'] as Map<dynamic, dynamic>? ?? const {};
    final venue = json['venue'] as Map<dynamic, dynamic>? ?? const {};
    final comp = json['compensation'] as Map<dynamic, dynamic>? ?? const {};
    final resp = json['responsibilities'] as Map<dynamic, dynamic>? ?? const {};
    final rawDeliv = json['deliverables'] as List<dynamic>? ?? const [];
    final rawRights = json['rights'] as List<dynamic>? ?? const [];
    return CollaborationTermsDraft(
      startsAt:
          DateTime.tryParse(window['starts_at'] as String? ?? '')?.toUtc() ??
          DateTime.now().toUtc(),
      endsAt:
          DateTime.tryParse(window['ends_at'] as String? ?? '')?.toUtc() ??
          DateTime.now().toUtc().add(const Duration(hours: 2)),
      venueType: venue['type'] as String? ?? 'STUDIO',
      venueName: venue['name'] as String? ?? '',
      venueAddressText: venue['address_text'] as String? ?? '',
      compensationType: comp['type'] as String? ?? 'TFP',
      payer: comp['payer'] as String?,
      payee: comp['payee'] as String?,
      amount: (comp['amount'] as num?)?.toDouble(),
      currency: comp['currency'] as String? ?? 'EGP',
      dueAt: comp['due_at'] as String?,
      deliverables: rawDeliv
          .whereType<Map<dynamic, dynamic>>()
          .map(TermsDeliverableEntry.fromJson)
          .toList(growable: false),
      brandResponsibilities: (resp['brand'] as List<dynamic>? ?? const [])
          .whereType<String>()
          .toList(growable: false),
      modelResponsibilities: (resp['model'] as List<dynamic>? ?? const [])
          .whereType<String>()
          .toList(growable: false),
      rights: rawRights.isEmpty
          ? const [
              TermsRightEntry(scope: 'PORTFOLIO', allowed: true),
              TermsRightEntry(scope: 'SOCIAL_MEDIA', allowed: false),
              TermsRightEntry(scope: 'PAID_ADVERTISING', allowed: false),
              TermsRightEntry(scope: 'OTHER_COMMERCIAL', allowed: false),
            ]
          : rawRights
                .whereType<Map<dynamic, dynamic>>()
                .map(TermsRightEntry.fromJson)
                .toList(growable: false),
    );
  }
}
