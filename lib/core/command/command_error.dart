class CommandError {
  const CommandError({
    required this.code,
    required this.messageKey,
    required this.retryable,
    this.nextAction,
  });
  final String code;
  final String messageKey;
  final bool retryable;
  final String? nextAction;

  static const canonicalCodes = <String>{
    'UNAUTHENTICATED',
    'FORBIDDEN_SCOPE',
    'MFA_REQUIRED',
    'NOT_TRUSTED',
    'ELIGIBILITY_PENDING',
    'SLOT_UNAVAILABLE',
    'HOLD_EXPIRED',
    'CASTING_FULL',
    'TERMS_VERSION_CHANGED',
    'GRANT_OVERLAP',
    'BUDGET_EXCEEDED',
    'REVIEW_NOT_ELIGIBLE',
    'CONFLICT_RETRY',
    'CONTENT_RIGHTS_DENIED',
    'RATE_LIMITED',
    'VALIDATION_ERROR',
    'NOT_FOUND',
    'ILLEGAL_TRANSITION',
    'QUOTA_EXCEEDED',
    'FEATURE_DISABLED',
    'CONFIRMATION_BLOCKED',
    'VERSION_CONFLICT',
  };

  factory CommandError.fromJson(
    Map<String, dynamic> json, {
    String? nextAction,
  }) {
    if (json.length != 3 ||
        !json.keys.toSet().containsAll({'code', 'message_key', 'retryable'})) {
      throw const FormatException('Invalid command error');
    }
    final code = json['code'] as String;
    final retryable = json['retryable'] as bool;
    if (!canonicalCodes.contains(code) ||
        retryable != (code == 'CONFLICT_RETRY')) {
      throw const FormatException('Invalid command error');
    }
    return CommandError(
      code: code,
      messageKey: json['message_key'] as String,
      retryable: retryable,
      nextAction: nextAction,
    );
  }
}
