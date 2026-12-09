import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/form_fields.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/auth/data/auth_repository.dart';
import 'package:beauty/features/auth/domain/auth_models.dart';
import 'package:beauty/features/legal/data/legal_documents_repository.dart';
import 'package:beauty/features/legal/domain/legal_document.dart';
import 'package:beauty/features/legal/presentation/legal_document_sheet.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

class ClientProfileOnboardingScreen extends ConsumerStatefulWidget {
  const ClientProfileOnboardingScreen({
    this.initialStatus,
    this.returnTo,
    required this.onCompleted,
    super.key,
  });

  final AccountOnboardingStatus? initialStatus;
  final String? returnTo;
  final ValueChanged<String?> onCompleted;

  @override
  ConsumerState<ClientProfileOnboardingScreen> createState() =>
      _ClientProfileOnboardingScreenState();
}

class _ClientProfileOnboardingScreenState
    extends ConsumerState<ClientProfileOnboardingScreen> {
  final _nameController = TextEditingController();
  final _uuid = const Uuid();

  AsyncViewStatus _loadStatus = AsyncViewStatus.loading;
  OnboardingLegalBundle? _legalBundle;
  AccountOnboardingStatus? _accountStatus;

  bool _acceptedConsents = false;
  bool _submitting = false;
  bool _profileSaved = false;
  int? _latestProfileVersion;
  String? _nameError;
  String? _consentError;
  String? _submitError;
  bool _isOfflineError = false;

  late String _profileIntentId = _uuid.v4();
  late String _consentsIntentId = _uuid.v4();

  @override
  void initState() {
    super.initState();
    _accountStatus = widget.initialStatus;
    _latestProfileVersion = widget.initialStatus?.profileVersion;
    final initialName = widget.initialStatus?.displayName?.trim();
    if (initialName != null && initialName.isNotEmpty) {
      _nameController.text = initialName;
    }
    _loadData();
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _loadData({String? notice}) async {
    setState(() {
      _loadStatus = AsyncViewStatus.loading;
      _submitError = notice;
      _isOfflineError = false;
    });
    try {
      final legalRepo = ref.read(legalDocumentsRepositoryProvider);
      final authRepo = ref.read(authRepositoryProvider);
      final bundle = await legalRepo.fetchLatestOnboardingDocuments();
      final status = _accountStatus ?? await authRepo.fetchOnboardingStatus();
      if (!mounted) return;
      if (_nameController.text.isEmpty &&
          status.displayName != null &&
          status.displayName!.trim().isNotEmpty) {
        _nameController.text = status.displayName!.trim();
      }
      setState(() {
        _accountStatus = status;
        _latestProfileVersion = status.profileVersion;
        _legalBundle = bundle;
        _loadStatus = bundle == null
            ? AsyncViewStatus.empty
            : AsyncViewStatus.data;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loadStatus = AsyncViewStatus.error);
    }
  }

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context)!;
    final trimmedName = _nameController.text.trim();
    final nameInvalid = trimmedName.length < 2 || trimmedName.length > 60;
    final consentMissing = !_acceptedConsents;

    if (nameInvalid || consentMissing) {
      setState(() {
        _nameError = nameInvalid ? l10n.onboardingNameInvalid : null;
        _consentError = consentMissing
            ? l10n.onboardingAcceptConsentsRequired
            : null;
      });
      return;
    }

    final bundle = _legalBundle;
    if (bundle == null) return;

    setState(() {
      _submitting = true;
      _nameError = null;
      _consentError = null;
      _submitError = null;
      _isOfflineError = false;
    });

    final authRepo = ref.read(authRepositoryProvider);

    if (!_profileSaved) {
      final profileResult = await authRepo.updateDisplayName(
        displayName: trimmedName,
        intentId: _profileIntentId,
        expectedVersion: _latestProfileVersion,
      );
      if (!mounted) return;
      if (!profileResult.isSuccess) {
        final err = profileResult.error!;
        setState(() {
          _submitting = false;
          _isOfflineError = err.code == 'TRANSPORT_FAILURE';
          _submitError = err.code == 'VALIDATION_ERROR'
              ? l10n.onboardingNameInvalid
              : l10n.onboardingSaveFailed;
        });
        return;
      }
      _profileSaved = true;
      _latestProfileVersion = profileResult.value;
    }

    final consentsResult = await authRepo.acceptOnboardingConsents(
      terms: bundle.terms,
      privacy: bundle.privacy,
      intentId: _consentsIntentId,
      expectedVersion: _latestProfileVersion,
    );
    if (!mounted) return;
    if (!consentsResult.isSuccess) {
      final err = consentsResult.error!;
      if (err.messageKey == 'LEGAL_DOCUMENT_VERSION_OUTDATED') {
        _consentsIntentId = _uuid.v4();
        setState(() {
          _submitting = false;
          _acceptedConsents = false;
        });
        await _loadData(notice: l10n.onboardingConsentsOutdated);
        return;
      }
      setState(() {
        _submitting = false;
        _isOfflineError = err.code == 'TRANSPORT_FAILURE';
        _submitError = l10n.onboardingSaveFailed;
      });
      return;
    }

    setState(() => _submitting = false);
    widget.onCompleted(sanitizeReturnTo(widget.returnTo));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = BeautyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppTopBar(title: l10n.onboardingProfileTitle),
      body: SafeArea(
        top: false,
        child: AsyncStateView<OnboardingLegalBundle>(
          status: _loadStatus,
          data: _legalBundle,
          message: l10n.onboardingLegalDocsUnavailable,
          onRetry: _loadData,
          dataBuilder: (context, bundle) => SingleChildScrollView(
            padding: const EdgeInsets.all(BeautySpacing.gutter),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_isOfflineError) ...[
                  OfflineBanner(onReconnect: _submit),
                  const SizedBox(height: BeautySpacing.space16),
                ] else if (_submitError != null) ...[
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
                          _submitError!,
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
                          l10n.onboardingProfileHeading,
                          style: textTheme.titleLarge,
                        ),
                      ),
                      const SizedBox(height: BeautySpacing.space6),
                      Text(
                        l10n.onboardingProfileSubtitle,
                        style: textTheme.bodyMedium?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: BeautySpacing.space20),
                      AppTextField(
                        label: l10n.onboardingNameLabel,
                        controller: _nameController,
                        helperText: l10n.onboardingNameHelper,
                        errorText: _nameError,
                        enabled: !_submitting && !_profileSaved,
                        autofillHints: const [AutofillHints.name],
                        onChanged: (_) {
                          if (!_profileSaved) {
                            _profileIntentId = _uuid.v4();
                          }
                          if (_nameError != null) {
                            setState(() => _nameError = null);
                          }
                        },
                      ),
                      const SizedBox(height: BeautySpacing.space16),
                      Wrap(
                        spacing: BeautySpacing.space8,
                        runSpacing: BeautySpacing.space8,
                        children: [
                          AppButton(
                            label: l10n.onboardingReadTerms,
                            variant: AppButtonVariant.ghost,
                            size: AppButtonSize.sm,
                            onPressed: () => LegalDocumentSheet.show(
                              context,
                              docType: LegalDocType.terms,
                              initialDocument: bundle.terms,
                            ),
                          ),
                          AppButton(
                            label: l10n.onboardingReadPrivacy,
                            variant: AppButtonVariant.ghost,
                            size: AppButtonSize.sm,
                            onPressed: () => LegalDocumentSheet.show(
                              context,
                              docType: LegalDocType.privacy,
                              initialDocument: bundle.privacy,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: BeautySpacing.space8),
                      AppCheckbox(
                        label: l10n.onboardingAcceptConsentsLabel,
                        value: _acceptedConsents,
                        errorText: _consentError,
                        onChanged: _submitting
                            ? null
                            : (checked) => setState(() {
                                _acceptedConsents = checked ?? false;
                                _consentError = null;
                              }),
                      ),
                      const SizedBox(height: BeautySpacing.space20),
                      AppButton(
                        label: l10n.onboardingSaveAndContinue,
                        loading: _submitting,
                        onPressed: _submitting ? null : _submit,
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
