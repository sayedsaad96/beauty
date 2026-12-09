enum AuthOtpError {
  invalidNumber,
  sendFailed,
  wrongCode,
  expired,
  rateLimited,
  networkError,
  unknown,
}

enum AuthStep { phone, otp }

class AccountOnboardingStatus {
  const AccountOnboardingStatus({
    required this.userId,
    required this.profileVersion,
    this.displayName,
    this.phoneE164,
    required this.hasTermsConsent,
    required this.hasPrivacyConsent,
  });

  final String userId;
  final int profileVersion;
  final String? displayName;
  final String? phoneE164;
  final bool hasTermsConsent;
  final bool hasPrivacyConsent;

  bool get hasValidName {
    final trimmed = displayName?.trim() ?? '';
    return trimmed.length >= 2 && trimmed.length <= 60;
  }

  bool get needsOnboarding =>
      !hasValidName || !hasTermsConsent || !hasPrivacyConsent;
}

class AuthSessionSummary {
  const AuthSessionSummary({required this.userId, this.phoneE164});

  final String userId;
  final String? phoneE164;
}

/// Validates a relative in-app return target so external URLs cannot be injected.
String? sanitizeReturnTo(String? returnTo) {
  if (returnTo == null) return null;
  final trimmed = returnTo.trim();
  if (trimmed.isEmpty) return null;
  if (!trimmed.startsWith('/') || trimmed.startsWith('//')) return null;
  if (trimmed.startsWith('/auth') ||
      trimmed.startsWith('/splash') ||
      trimmed.startsWith('/welcome')) {
    return null;
  }
  return trimmed;
}
