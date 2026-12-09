import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/form_fields.dart';
import 'package:beauty/design_system/components/formatted_text.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/auth/domain/auth_models.dart';
import 'package:beauty/features/auth/presentation/auth_controller.dart';
import 'package:beauty/features/auth/presentation/phone_auth_screen.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show NumberFormat;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

class OtpVerifyScreen extends ConsumerStatefulWidget {
  const OtpVerifyScreen({
    this.returnTo,
    this.onExistingUserSignedIn,
    this.onNeedsOnboarding,
    super.key,
  });

  final String? returnTo;
  final ValueChanged<String?>? onExistingUserSignedIn;
  final void Function(AccountOnboardingStatus status, String? returnTo)?
  onNeedsOnboarding;

  @override
  ConsumerState<OtpVerifyScreen> createState() => _OtpVerifyScreenState();
}

class _OtpVerifyScreenState extends ConsumerState<OtpVerifyScreen> {
  final _otpController = TextEditingController();
  bool _incompleteSubmitted = false;

  @override
  void dispose() {
    _otpController.dispose();
    super.dispose();
  }

  Future<void> _verify() async {
    final code = _otpController.text.trim();
    if (code.length < 6) {
      setState(() => _incompleteSubmitted = true);
      return;
    }
    setState(() => _incompleteSubmitted = false);
    final outcome = await ref
        .read(authFlowControllerProvider.notifier)
        .verifyCode(code);
    if (!mounted) return;
    final safeReturn = sanitizeReturnTo(widget.returnTo);
    final status = ref.read(authFlowControllerProvider).onboardingStatus;
    switch (outcome) {
      case AuthFlowOutcome.completedExistingUser:
        widget.onExistingUserSignedIn?.call(safeReturn);
      case AuthFlowOutcome.needsProfileOnboarding:
        if (status != null) {
          widget.onNeedsOnboarding?.call(status, safeReturn);
        }
      case AuthFlowOutcome.none:
        break;
    }
  }

  Future<void> _resend() async {
    setState(() => _incompleteSubmitted = false);
    await ref.read(authFlowControllerProvider.notifier).resendOtp();
  }

  void _editPhone() {
    setState(() => _incompleteSubmitted = false);
    _otpController.clear();
    ref.read(authFlowControllerProvider.notifier).editPhone();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(authFlowControllerProvider);
    final l10n = AppLocalizations.of(context)!;
    final colors = BeautyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;
    final error = state.error;
    final isLockedOut = error == AuthOtpError.rateLimited;
    final fieldError = _incompleteSubmitted
        ? l10n.authOtpErrorCodeIncomplete
        : (error == AuthOtpError.wrongCode || error == AuthOtpError.expired)
        ? authOtpErrorMessage(l10n, error!)
        : null;

    final formattedSeconds = NumberFormat.decimalPattern('ar_EG')
        .format(state.resendSecondsRemaining);
    final resendLabel = state.resendSecondsRemaining > 0
        ? l10n.authOtpResendIn(formattedSeconds)
        : l10n.authOtpResend;

    return Scaffold(
      appBar: AppTopBar(
        title: l10n.authOtpScreenTitle,
        backLabel: l10n.designBack,
        onBack: _editPhone,
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(BeautySpacing.gutter),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (error == AuthOtpError.networkError) ...[
                OfflineBanner(onReconnect: _verify),
                const SizedBox(height: BeautySpacing.space16),
              ] else if (isLockedOut) ...[
                Semantics(
                  liveRegion: true,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.dangerContainer,
                      borderRadius: BeautyRadii.md,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(BeautySpacing.space12),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ExcludeSemantics(
                            child: Icon(
                              LucideIcons.circleAlert,
                              color: colors.danger,
                            ),
                          ),
                          const SizedBox(width: BeautySpacing.space12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  l10n.authOtpLockoutTitle,
                                  style: textTheme.titleSmall?.copyWith(
                                    color: colors.danger,
                                  ),
                                ),
                                const SizedBox(height: BeautySpacing.space4),
                                Text(
                                  authOtpErrorMessage(l10n, error!),
                                  style: textTheme.bodyMedium?.copyWith(
                                    color: colors.danger,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: BeautySpacing.space16),
              ] else if (error == AuthOtpError.sendFailed ||
                  error == AuthOtpError.unknown ||
                  error == AuthOtpError.invalidNumber) ...[
                Semantics(
                  liveRegion: true,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.dangerContainer,
                      borderRadius: BeautyRadii.md,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(BeautySpacing.space12),
                      child: Text(
                        authOtpErrorMessage(l10n, error!),
                        style: textTheme.bodyMedium?.copyWith(
                          color: colors.danger,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: BeautySpacing.space16),
              ],
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        l10n.authOtpHeading,
                        style: textTheme.titleLarge,
                      ),
                    ),
                    const SizedBox(height: BeautySpacing.space6),
                    Wrap(
                      spacing: BeautySpacing.space6,
                      runSpacing: BeautySpacing.space4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          l10n.authOtpSentTo,
                          style: textTheme.bodyMedium?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                        if (state.phoneE164 != null)
                          PhoneText(state.phoneE164!),
                      ],
                    ),
                    const SizedBox(height: BeautySpacing.space20),
                    OtpField(
                      label: l10n.authOtpFieldLabel,
                      controller: _otpController,
                      length: 6,
                      errorText: fieldError,
                      enabled: !state.isSubmitting && !isLockedOut,
                      onChanged: (_) {
                        if (_incompleteSubmitted) {
                          setState(() => _incompleteSubmitted = false);
                        }
                        ref
                            .read(authFlowControllerProvider.notifier)
                            .clearError();
                      },
                    ),
                    const SizedBox(height: BeautySpacing.space20),
                    AppButton(
                      label: l10n.authOtpVerifyCta,
                      loading: state.isSubmitting,
                      onPressed: state.isSubmitting || isLockedOut
                          ? null
                          : _verify,
                    ),
                    const SizedBox(height: BeautySpacing.space12),
                    AppButton(
                      label: resendLabel,
                      variant: AppButtonVariant.outline,
                      onPressed: state.canResend && !isLockedOut
                          ? _resend
                          : null,
                    ),
                    const SizedBox(height: BeautySpacing.space8),
                    AppButton(
                      label: l10n.authOtpChangePhone,
                      variant: AppButtonVariant.ghost,
                      onPressed: state.isSubmitting ? null : _editPhone,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
