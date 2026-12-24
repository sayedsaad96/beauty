class CrmCustomerItem {
  const CrmCustomerItem({
    required this.id,
    required this.brandId,
    required this.displayName,
    this.phoneE164,
    required this.version,
    this.erasedAt,
  });

  final String id;
  final String brandId;
  final String displayName;
  final String? phoneE164;
  final int version;
  final DateTime? erasedAt;

  bool get isErased => erasedAt != null;
}

class CrmCustomerNote {
  const CrmCustomerNote({
    required this.id,
    required this.branchId,
    required this.body,
    required this.createdAt,
  });

  final String id;
  final String branchId;
  final String body;
  final DateTime createdAt;
}

class CrmCustomerConsent {
  const CrmCustomerConsent({
    required this.id,
    required this.consentType,
    required this.granted,
    required this.recordedAt,
  });

  final String id;
  final String consentType;
  final bool granted;
  final DateTime recordedAt;
}

class CrmCustomerDetailData {
  const CrmCustomerDetailData({
    required this.customer,
    required this.notes,
    required this.consents,
    required this.bookingCodes,
    required this.branches,
    required this.canViewContact,
  });

  final CrmCustomerItem customer;
  final List<CrmCustomerNote> notes;
  final List<CrmCustomerConsent> consents;
  final List<String> bookingCodes;
  final Map<String, String> branches;
  final bool canViewContact;
}
