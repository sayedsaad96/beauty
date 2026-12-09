import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/form_fields.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/auth/domain/auth_models.dart';
import 'package:beauty/features/auth/presentation/auth_controller.dart';
import 'package:beauty/features/auth/presentation/otp_verify_screen.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

String authOtpErrorMessage(AppLocalizations l10n, AuthOtpError error) =>
    switch (error) {
      AuthOtpError.invalidNumber => l10n.authOtpErrorInvalidNumber,
      AuthOtpError.sendFailed => l10n.authOtpErrorSendFailed,
      AuthOtpError.wrongCode => l10n.authOtpErrorWrongCode,
      AuthOtpError.expired => l10n.authOtpErrorExpired,
      AuthOtpError.rateLimited => l10n.authOtpErrorRateLimited,
      AuthOtpError.networkError => l10n.authOtpErrorNetwork,
      AuthOtpError.unknown => l10n.authOtpErrorUnknown,
    };

class PhoneAuthScreen extends ConsumerStatefulWidget {
  const PhoneAuthScreen({
    this.returnTo,
    this.onExistingUserSignedIn,
    this.onNeedsOnboarding,
    this.onBack,
    super.key,
  });

  final String? returnTo;
  final ValueChanged<String?>? onExistingUserSignedIn;
  final void Function(AccountOnboardingStatus status, String? returnTo)?
  onNeedsOnboarding;
  final VoidCallback? onBack;

  @override
  ConsumerState<PhoneAuthScreen> createState() => _PhoneAuthScreenState();
}

class _PhoneAuthScreenState extends ConsumerState<PhoneAuthScreen> {
  final _phoneController = TextEditingController();

  @override
  void dispose() {
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    await ref
        .read(authFlowControllerProvider.notifier)
        .submitPhone(_phoneController.text);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(authFlowControllerProvider);
    if (state.step == AuthStep.otp && state.phoneE164 != null) {
      return OtpVerifyScreen(
        returnTo: widget.returnTo,
        onExistingUserSignedIn: widget.onExistingUserSignedIn,
        onNeedsOnboarding: widget.onNeedsOnboarding,
      );
    }

    final l10n = AppLocalizations.of(context)!;
    final colors = BeautyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;
    final safeReturn = sanitizeReturnTo(widget.returnTo);
    final error = state.error;
    final fieldError = error == AuthOtpError.invalidNumber
        ? authOtpErrorMessage(l10n, error!)
        : null;

    return Scaffold(
      appBar: AppTopBar(
        title: l10n.authPhoneScreenTitle,
        backLabel: l10n.designBack,
        onBack: widget.onBack,
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(BeautySpacing.gutter),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (safeReturn != null) ...[
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.surfaceAccent,
                    borderRadius: BeautyRadii.lg,
                    border: Border.all(color: colors.outline),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(BeautySpacing.space12),
                    child: Text(
                      l10n.authReturnContextBanner,
                      style: textTheme.bodyMedium?.copyWith(
                        color: colors.onSurface,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: BeautySpacing.space16),
              ],
              if (error == AuthOtpError.networkError) ...[
                OfflineBanner(onReconnect: _submit),
                const SizedBox(height: BeautySpacing.space16),
              ] else if (error == AuthOtpError.rateLimited) ...[
                _AuthNoticeBanner(
                  title: l10n.authOtpLockoutTitle,
                  message: authOtpErrorMessage(l10n, error!),
                  isDanger: true,
                ),
                const SizedBox(height: BeautySpacing.space16),
              ] else if (error != null &&
                  error != AuthOtpError.invalidNumber) ...[
                _AuthNoticeBanner(
                  message: authOtpErrorMessage(l10n, error),
                  isDanger: true,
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
                        l10n.authPhoneHeading,
                        style: textTheme.titleLarge,
                      ),
                    ),
                    const SizedBox(height: BeautySpacing.space6),
                    Text(
                      l10n.authPhoneDescription,
                      style: textTheme.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: BeautySpacing.space20),
                    PhoneField(
                      label: l10n.authPhoneFieldLabel,
                      controller: _phoneController,
                      helperText: l10n.authPhoneFieldHelper,
                      errorText: fieldError,
                      enabled: !state.isSubmitting,
                      onChanged: (_) => ref
                          .read(authFlowControllerProvider.notifier)
                          .clearError(),
                    ),
                    const SizedBox(height: BeautySpacing.space20),
                    AppButton(
                      label: l10n.authSendOtpCta,
                      loading: state.isSubmitting,
                      onPressed: state.isSubmitting ? null : _submit,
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

class _AuthNoticeBanner extends StatelessWidget {
  const _AuthNoticeBanner({
    this.title,
    required this.message,
    this.isDanger = false,
  });

  final String? title;
  final String message;
  final bool isDanger;

  @override
  Widget build(BuildContext context) {
    final colors = BeautyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;
    final bg = isDanger ? colors.dangerContainer : colors.warningContainer;
    final fg = isDanger ? colors.danger : colors.warning;
    return Semantics(
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(color: bg, borderRadius: BeautyRadii.md),
        child: Padding(
          padding: const EdgeInsets.all(BeautySpacing.space12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExcludeSemantics(
                child: Icon(
                  isDanger
                      ? LucideIcons.circleAlert
                      : LucideIcons.triangleAlert,
                  color: fg,
                ),
              ),
              const SizedBox(width: BeautySpacing.space12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (title != null) ...[
                      Text(
                        title!,
                        style: textTheme.titleSmall?.copyWith(color: fg),
                      ),
                      const SizedBox(height: BeautySpacing.space4),
                    ],
                    Text(
                      message,
                      style: textTheme.bodyMedium?.copyWith(color: fg),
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
