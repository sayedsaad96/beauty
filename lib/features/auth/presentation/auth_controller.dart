import 'dart:async';

import 'package:beauty/core/format/phone.dart';
import 'package:beauty/features/auth/data/auth_repository.dart';
import 'package:beauty/features/auth/domain/auth_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Normalizes Egyptian mobile input typed next to a `+20` prefix (10 local
/// digits `1xxxxxxxxx`, 11 local digits `01xxxxxxxxx`, or full `+201xxxxxxxxx`),
/// supporting both Western and Arabic-Indic digits.
String normalizePhoneFieldInput(String raw) {
  final stripped = raw.replaceAll(RegExp(r'[\s\-()]'), '');
  final ascii = String.fromCharCodes(
    stripped.runes.map(
      (rune) => rune >= 0x660 && rune <= 0x669 ? rune - 0x660 + 0x30 : rune,
    ),
  );
  if (RegExp(r'^1[0125][0-9]{8}$').hasMatch(ascii)) {
    return normalizeEgyptianMobile('0$ascii');
  }
  return normalizeEgyptianMobile(ascii);
}

enum AuthFlowOutcome { none, completedExistingUser, needsProfileOnboarding }

class AuthFlowState {
  const AuthFlowState({
    this.step = AuthStep.phone,
    this.phoneE164,
    this.isSubmitting = false,
    this.error,
    this.resendSecondsRemaining = 0,
    this.outcome = AuthFlowOutcome.none,
    this.onboardingStatus,
  });

  final AuthStep step;
  final String? phoneE164;
  final bool isSubmitting;
  final AuthOtpError? error;
  final int resendSecondsRemaining;
  final AuthFlowOutcome outcome;
  final AccountOnboardingStatus? onboardingStatus;

  bool get canResend => !isSubmitting && resendSecondsRemaining == 0;

  AuthFlowState copyWith({
    AuthStep? step,
    String? phoneE164,
    bool? isSubmitting,
    AuthOtpError? error,
    bool clearError = false,
    int? resendSecondsRemaining,
    AuthFlowOutcome? outcome,
    AccountOnboardingStatus? onboardingStatus,
  }) => AuthFlowState(
    step: step ?? this.step,
    phoneE164: phoneE164 ?? this.phoneE164,
    isSubmitting: isSubmitting ?? this.isSubmitting,
    error: clearError ? null : (error ?? this.error),
    resendSecondsRemaining:
        resendSecondsRemaining ?? this.resendSecondsRemaining,
    outcome: outcome ?? this.outcome,
    onboardingStatus: onboardingStatus ?? this.onboardingStatus,
  );
}

final authResendDurationSecondsProvider = Provider<int>((ref) => 60);

final authFlowControllerProvider =
    NotifierProvider.autoDispose<AuthFlowController, AuthFlowState>(
      AuthFlowController.new,
    );

class AuthFlowController extends Notifier<AuthFlowState> {
  Timer? _resendTimer;

  @override
  AuthFlowState build() {
    ref.onDispose(_cancelTimer);
    return const AuthFlowState();
  }

  void _cancelTimer() {
    _resendTimer?.cancel();
    _resendTimer = null;
  }

  void _startResendCountdown() {
    _cancelTimer();
    final total = ref.read(authResendDurationSecondsProvider);
    state = state.copyWith(resendSecondsRemaining: total);
    if (total <= 0) return;
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      final next = state.resendSecondsRemaining - 1;
      if (next <= 0) {
        _cancelTimer();
        state = state.copyWith(resendSecondsRemaining: 0);
      } else {
        state = state.copyWith(resendSecondsRemaining: next);
      }
    });
  }

  void clearError() {
    if (state.error != null) {
      state = state.copyWith(clearError: true);
    }
  }

  void editPhone() {
    _cancelTimer();
    state = state.copyWith(
      step: AuthStep.phone,
      clearError: true,
      resendSecondsRemaining: 0,
      outcome: AuthFlowOutcome.none,
    );
  }

  Future<bool> submitPhone(String rawInput) async {
    if (state.isSubmitting) return false;
    final String e164;
    try {
      e164 = normalizePhoneFieldInput(rawInput);
    } on FormatException {
      state = state.copyWith(error: AuthOtpError.invalidNumber);
      return false;
    }

    state = state.copyWith(
      isSubmitting: true,
      clearError: true,
      phoneE164: e164,
    );
    final result = await ref.read(authRepositoryProvider).sendOtp(e164);
    if (!ref.mounted) return false;
    if (!result.isSuccess) {
      state = state.copyWith(isSubmitting: false, error: result.error);
      return false;
    }
    state = state.copyWith(
      step: AuthStep.otp,
      isSubmitting: false,
      clearError: true,
    );
    _startResendCountdown();
    return true;
  }

  Future<bool> resendOtp() async {
    final phone = state.phoneE164;
    if (phone == null || !state.canResend) return false;
    state = state.copyWith(isSubmitting: true, clearError: true);
    final result = await ref.read(authRepositoryProvider).sendOtp(phone);
    if (!ref.mounted) return false;
    if (!result.isSuccess) {
      state = state.copyWith(isSubmitting: false, error: result.error);
      return false;
    }
    state = state.copyWith(isSubmitting: false, clearError: true);
    _startResendCountdown();
    return true;
  }

  Future<AuthFlowOutcome> verifyCode(String rawCode) async {
    if (state.isSubmitting) return AuthFlowOutcome.none;
    final phone = state.phoneE164;
    if (phone == null) {
      state = state.copyWith(
        step: AuthStep.phone,
        error: AuthOtpError.invalidNumber,
      );
      return AuthFlowOutcome.none;
    }
    final digits = rawCode.trim();
    if (!RegExp(r'^[0-9]{6}$').hasMatch(digits)) {
      state = state.copyWith(error: AuthOtpError.wrongCode);
      return AuthFlowOutcome.none;
    }

    state = state.copyWith(isSubmitting: true, clearError: true);
    final repo = ref.read(authRepositoryProvider);
    final verifyResult = await repo.verifyOtp(phoneE164: phone, code: digits);
    if (!ref.mounted) return AuthFlowOutcome.none;
    if (!verifyResult.isSuccess) {
      state = state.copyWith(isSubmitting: false, error: verifyResult.error);
      return AuthFlowOutcome.none;
    }

    try {
      final onboarding = await repo.fetchOnboardingStatus();
      if (!ref.mounted) return AuthFlowOutcome.none;
      _cancelTimer();
      final outcome = onboarding.needsOnboarding
          ? AuthFlowOutcome.needsProfileOnboarding
          : AuthFlowOutcome.completedExistingUser;
      state = state.copyWith(
        isSubmitting: false,
        clearError: true,
        outcome: outcome,
        onboardingStatus: onboarding,
      );
      return outcome;
    } catch (_) {
      if (!ref.mounted) return AuthFlowOutcome.none;
      state = state.copyWith(
        isSubmitting: false,
        error: AuthOtpError.networkError,
      );
      return AuthFlowOutcome.none;
    }
  }
}
