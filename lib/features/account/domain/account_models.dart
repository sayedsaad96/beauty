class AccountProfile {
  const AccountProfile({
    required this.userId,
    required this.version,
    this.displayName,
    this.phoneE164,
    this.accountStatus = 'ACTIVE',
  });

  final String userId;
  final int version;
  final String? displayName;
  final String? phoneE164;
  final String accountStatus;

  bool get isDeletionPending => accountStatus == 'DELETION_PENDING';

  AccountProfile copyWith({
    int? version,
    String? displayName,
    String? phoneE164,
    String? accountStatus,
  }) => AccountProfile(
    userId: userId,
    version: version ?? this.version,
    displayName: displayName ?? this.displayName,
    phoneE164: phoneE164 ?? this.phoneE164,
    accountStatus: accountStatus ?? this.accountStatus,
  );
}
