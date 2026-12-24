import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/app_toast.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/form_fields.dart';
import 'package:beauty/design_system/components/formatted_text.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/account/data/account_repository.dart';
import 'package:beauty/features/account/domain/account_models.dart';
import 'package:beauty/features/auth/domain/auth_models.dart';
import 'package:beauty/features/auth/presentation/auth_controller.dart';
import 'package:beauty/features/auth/presentation/phone_auth_screen.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class PhoneChangeScreen extends ConsumerStatefulWidget {
  const PhoneChangeScreen({this.onBack, this.onChanged, super.key});

  final VoidCallback? onBack;
  final VoidCallback? onChanged;

  @override
  ConsumerState<PhoneChangeScreen> createState() => _PhoneChangeScreenState();
}

class _PhoneChangeScreenState extends ConsumerState<PhoneChangeScreen> {
  final _phoneController = TextEditingController();
  final _otpController = TextEditingController();

  AsyncViewStatus _loadStatus = AsyncViewStatus.loading;
  AccountProfile? _profile;
  String? _pendingNewPhone;
  bool _submitting = false;
  bool _reauthSent = false;
  bool _reauthVerified = false;
  String? _fieldError;
  AuthOtpError? _otpError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _otpController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loadStatus = AsyncViewStatus.loading);
    try {
      final profile = await ref.read(accountRepositoryProvider).fetchProfile();
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _loadStatus = AsyncViewStatus.data;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadStatus = AsyncViewStatus.error);
    }
  }

  Future<void> _sendReauth() async {
    if (_submitting) return;
    setState(() {
      _submitting = true;
      _fieldError = null;
      _otpError = null;
    });
    final result = await ref
        .read(accountRepositoryProvider)
        .sendPhoneChangeReauth();
    if (!mounted) return;
    setState(() {
      _submitting = false;
      if (result.isSuccess) {
        _reauthSent = true;
        _otpController.clear();
      } else {
        _otpError = result.error;
      }
    });
  }

  Future<void> _confirmReauth() async {
    if (_submitting) return;
    final code = _otpController.text.trim();
    if (!RegExp(r'^[0-9]{6}$').hasMatch(code)) {
      setState(
        () =>
            _fieldError = AppLocalizations.of(context)!
                .authOtpErrorCodeIncomplete,
      );
      return;
    }
    setState(() {
      _submitting = true;
      _fieldError = null;
      _otpError = null;
    });
    final result = await ref
        .read(accountRepositoryProvider)
        .verifyPhoneChangeReauth(code);
    if (!mounted) return;
    setState(() {
      _submitting = false;
      if (result.isSuccess) {
        _reauthVerified = true;
        _otpController.clear();
      } else {
        _otpError = result.error;
      }
    });
  }

  Future<void> _sendOtpToNewPhone() async {
    if (_submitting) return;
    final l10n = AppLocalizations.of(context)!;
    final String normalized;
    try {
      normalized = normalizePhoneFieldInput(_phoneController.text);
    } on FormatException {
      setState(() {
        _fieldError = l10n.authOtpErrorInvalidNumber;
        _otpError = null;
      });
      return;
    }

    if (_profile?.phoneE164 == normalized) {
      setState(() {
        _fieldError = l10n.accountPhoneChangeSameNumber;
        _otpError = null;
      });
      return;
    }

    setState(() {
      _submitting = true;
      _fieldError = null;
      _otpError = null;
    });

    final result = await ref
        .read(accountRepositoryProvider)
        .initiatePhoneChange(normalized);
    if (!mounted) return;

    if (!result.isSuccess) {
      setState(() {
        _submitting = false;
        _otpError = result.error;
        if (result.error == AuthOtpError.expired) {
          _reauthSent = false;
          _reauthVerified = false;
        }
      });
      return;
    }

    setState(() {
      _submitting = false;
      _pendingNewPhone = normalized;
    });
  }

  Future<void> _confirmNewPhone() async {
    final newPhone = _pendingNewPhone;
    if (_submitting || newPhone == null) return;
    final l10n = AppLocalizations.of(context)!;
    final code = _otpController.text.trim();
    if (!RegExp(r'^[0-9]{6}$').hasMatch(code)) {
      setState(() => _fieldError = l10n.authOtpErrorCodeIncomplete);
      return;
    }

    setState(() {
      _submitting = true;
      _fieldError = null;
      _otpError = null;
    });

    final result = await ref
        .read(accountRepositoryProvider)
        .verifyPhoneChange(newPhoneE164: newPhone, code: code);
    if (!mounted) return;

    if (!result.isSuccess) {
      setState(() {
        _submitting = false;
        _otpError = result.error;
        if (result.error == AuthOtpError.expired) {
          _pendingNewPhone = null;
          _reauthSent = false;
          _reauthVerified = false;
          _otpController.clear();
        }
      });
      return;
    }

    setState(() {
      _submitting = false;
      _profile = _profile?.copyWith(phoneE164: newPhone);
      _pendingNewPhone = null;
      _reauthSent = false;
      _reauthVerified = false;
      _phoneController.clear();
      _otpController.clear();
    });
    AppToast.show(
      context,
      l10n.accountPhoneChangeSuccess,
      tone: AppToastTone.success,
    );
    widget.onChanged?.call();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = BeautyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppTopBar(
        title: l10n.accountPhoneChangeTitle,
        backLabel: l10n.designBack,
        onBack: widget.onBack,
      ),
      body: SafeArea(
        top: false,
        child: AsyncStateView<AccountProfile>(
          status: _loadStatus,
          data: _profile,
          onRetry: _load,
          dataBuilder: (context, profile) => SingleChildScrollView(
            padding: const EdgeInsets.all(BeautySpacing.gutter),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_otpError == AuthOtpError.networkError) ...[
                  OfflineBanner(
                    onReconnect: !_reauthVerified
                        ? (_reauthSent ? _confirmReauth : _sendReauth)
                        : (_pendingNewPhone == null
                              ? _sendOtpToNewPhone
                              : _confirmNewPhone),
                  ),
                  const SizedBox(height: BeautySpacing.space16),
                ] else if (_otpError != null) ...[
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
                          authOtpErrorMessage(l10n, _otpError!),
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
                  child: !_reauthVerified
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (profile.phoneE164 != null) ...[
                              Text(l10n.accountPhoneChangeCurrentLabel),
                              const SizedBox(height: BeautySpacing.space4),
                              PhoneText(profile.phoneE164!, masked: true),
                              const SizedBox(height: BeautySpacing.space16),
                            ],
                            Text(
                              _reauthSent
                                  ? l10n.accountPhoneReauthHeading
                                  : l10n.accountPhoneReauthIntro,
                            ),
                            const SizedBox(height: BeautySpacing.space20),
                            if (_reauthSent) ...[
                              OtpField(
                                label: l10n.authOtpFieldLabel,
                                controller: _otpController,
                                length: 6,
                                errorText: _fieldError,
                                enabled: !_submitting,
                              ),
                              const SizedBox(height: BeautySpacing.space20),
                            ],
                            AppButton(
                              label: _reauthSent
                                  ? l10n.accountPhoneReauthConfirm
                                  : l10n.accountPhoneReauthSend,
                              loading: _submitting,
                              onPressed: _submitting
                                  ? null
                                  : (_reauthSent
                                        ? _confirmReauth
                                        : _sendReauth),
                            ),
                            if (_reauthSent) ...[
                              const SizedBox(height: BeautySpacing.space8),
                              AppButton(
                                label: l10n.authOtpResend,
                                variant: AppButtonVariant.ghost,
                                onPressed: _submitting ? null : _sendReauth,
                              ),
                            ],
                          ],
                        )
                      : _pendingNewPhone == null
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            if (profile.phoneE164 != null) ...[
                              Text(
                                l10n.accountPhoneChangeCurrentLabel,
                                style: textTheme.labelMedium?.copyWith(
                                  color: colors.onSurfaceVariant,
                                ),
                              ),
                              const SizedBox(height: BeautySpacing.space4),
                              PhoneText(profile.phoneE164!, masked: true),
                              const SizedBox(height: BeautySpacing.space16),
                            ],
                            Text(
                              l10n.accountPhoneChangeIntro,
                              style: textTheme.bodyMedium?.copyWith(
                                color: colors.onSurfaceVariant,
                              ),
                            ),
                            const SizedBox(height: BeautySpacing.space20),
                            PhoneField(
                              label: l10n.accountPhoneChangeNewFieldLabel,
                              controller: _phoneController,
                              helperText: l10n.authPhoneFieldHelper,
                              errorText: _fieldError,
                              enabled: !_submitting,
                              onChanged: (_) {
                                if (_fieldError != null || _otpError != null) {
                                  setState(() {
                                    _fieldError = null;
                                    _otpError = null;
                                  });
                                }
                              },
                            ),
                            const SizedBox(height: BeautySpacing.space20),
                            AppButton(
                              label: l10n.accountPhoneChangeSendOtpCta,
                              loading: _submitting,
                              onPressed: _submitting
                                  ? null
                                  : _sendOtpToNewPhone,
                            ),
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Semantics(
                              header: true,
                              child: Text(
                                l10n.accountPhoneChangeOtpHeading,
                                style: textTheme.titleLarge,
                              ),
                            ),
                            const SizedBox(height: BeautySpacing.space6),
                            PhoneText(_pendingNewPhone!),
                            const SizedBox(height: BeautySpacing.space20),
                            OtpField(
                              label: l10n.authOtpFieldLabel,
                              controller: _otpController,
                              length: 6,
                              errorText: _fieldError,
                              enabled: !_submitting,
                              onChanged: (_) {
                                if (_fieldError != null || _otpError != null) {
                                  setState(() {
                                    _fieldError = null;
                                    _otpError = null;
                                  });
                                }
                              },
                            ),
                            const SizedBox(height: BeautySpacing.space20),
                            AppButton(
                              label: l10n.accountPhoneChangeConfirmCta,
                              loading: _submitting,
                              onPressed: _submitting ? null : _confirmNewPhone,
                            ),
                            const SizedBox(height: BeautySpacing.space8),
                            AppButton(
                              label: l10n.authOtpChangePhone,
                              variant: AppButtonVariant.ghost,
                              onPressed: _submitting
                                  ? null
                                  : () => setState(() {
                                      _pendingNewPhone = null;
                                      _otpController.clear();
                                      _fieldError = null;
                                      _otpError = null;
                                    }),
                            ),
                          ],
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
