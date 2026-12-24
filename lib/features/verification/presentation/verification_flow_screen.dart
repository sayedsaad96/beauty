import 'package:beauty/core/env/env.dart';
import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/app_toast.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/verification/data/verification_repository.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

enum _VerificationStep {
  consent,
  cameraOverlay,
  processing,
  passed,
  failed,
  expired,
  providerPending,
}

class VerificationFlowScreen extends ConsumerStatefulWidget {
  const VerificationFlowScreen({required this.env, this.onBack, super.key});

  final Env env;
  final VoidCallback? onBack;

  @override
  ConsumerState<VerificationFlowScreen> createState() =>
      _VerificationFlowScreenState();
}

class _VerificationFlowScreenState
    extends ConsumerState<VerificationFlowScreen> {
  final _uuid = const Uuid();
  _VerificationStep _step = _VerificationStep.consent;
  bool _consentChecked = false;
  bool _busy = false;
  String? _sessionToken;

  @override
  void initState() {
    super.initState();
    _checkCurrent();
  }

  Future<void> _checkCurrent() async {
    try {
      final latest = await ref
          .read(verificationRepositoryProvider)
          .fetchLatestStatus();
      if (!mounted || latest == null) return;
      if (latest.isPassed) {
        setState(() => _step = _VerificationStep.passed);
      } else if (latest.isExpired) {
        setState(() => _step = _VerificationStep.expired);
      } else if (latest.isFailed) {
        setState(() => _step = _VerificationStep.failed);
      }
    } catch (_) {
      // Remain on consent step when no prior check exists.
    }
  }

  Future<void> _startSession() async {
    final sdk = ref.read(verificationSdkProvider(widget.env));
    if (sdk == null) {
      setState(() => _step = _VerificationStep.providerPending);
      return;
    }
    if (_busy) return;
    setState(() => _busy = true);
    final res = await ref
        .read(verificationRepositoryProvider)
        .startSession(intentId: _uuid.v4());
    if (!mounted) return;
    setState(() => _busy = false);
    if (res.isSuccess) {
      setState(() {
        _sessionToken = res.value;
        _step = _VerificationStep.cameraOverlay;
      });
    } else {
      AppToast.show(context, res.error!.messageKey, tone: AppToastTone.danger);
    }
  }

  Future<void> _captureAndPoll() async {
    final sdk = ref.read(verificationSdkProvider(widget.env));
    final token = _sessionToken;
    if (sdk == null || token == null) {
      setState(() => _step = _VerificationStep.providerPending);
      return;
    }
    setState(() => _step = _VerificationStep.processing);
    final completed = await sdk.captureLivenessSession(sessionToken: token);
    if (!mounted) return;
    if (!completed) {
      setState(() => _step = _VerificationStep.failed);
      return;
    }
    final status = await ref
        .read(verificationRepositoryProvider)
        .fetchLatestStatus();
    if (!mounted) return;
    if (status == null || status.result == 'PENDING') {
      setState(() => _step = _VerificationStep.processing);
    } else if (status.isPassed) {
      setState(() => _step = _VerificationStep.passed);
    } else if (status.isExpired) {
      setState(() => _step = _VerificationStep.expired);
    } else {
      setState(() => _step = _VerificationStep.failed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = BeautyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppTopBar(title: l10n.verificationTitle, onBack: widget.onBack),
      body: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(BeautySpacing.gutter),
          child: switch (_step) {
            _VerificationStep.providerPending => AppCard(
              child: Text(
                l10n.verificationProviderPending,
                style: textTheme.bodyMedium,
              ),
            ),
            _VerificationStep.consent => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.verificationConsentTitle,
                        style: textTheme.titleLarge,
                      ),
                      const SizedBox(height: BeautySpacing.space8),
                      Text(
                        l10n.verificationConsentBody,
                        style: textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: BeautySpacing.space12),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: _consentChecked,
                  title: Text(l10n.verificationConsentCheckbox),
                  onChanged: (v) =>
                      setState(() => _consentChecked = v ?? false),
                ),
                const SizedBox(height: BeautySpacing.space16),
                AppButton(
                  label: l10n.verificationStartCta,
                  loading: _busy,
                  onPressed: _consentChecked ? _startSession : null,
                ),
              ],
            ),
            _VerificationStep.cameraOverlay => Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.plumDeep,
                      borderRadius: BeautyRadii.lg,
                    ),
                    child: Center(
                      child: Container(
                        width: 220,
                        height: 290,
                        decoration: BoxDecoration(
                          borderRadius: const BorderRadius.all(
                            Radius.elliptical(110, 145),
                          ),
                          border: Border.all(color: colors.champagne, width: 3),
                        ),
                        alignment: Alignment.bottomCenter,
                        padding: const EdgeInsets.all(BeautySpacing.space16),
                        child: Text(
                          l10n.verificationCameraHint,
                          textAlign: TextAlign.center,
                          style: textTheme.bodySmall?.copyWith(
                            color: colors.champagne,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: BeautySpacing.space16),
                AppButton(
                  label: l10n.verificationCameraCaptureCta,
                  onPressed: _captureAndPoll,
                ),
              ],
            ),
            _VerificationStep.processing => AppCard(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(),
                  const SizedBox(height: BeautySpacing.space12),
                  Text(
                    l10n.verificationProcessingTitle,
                    style: textTheme.titleMedium,
                  ),
                  const SizedBox(height: BeautySpacing.space4),
                  Text(
                    l10n.verificationProcessingBody,
                    textAlign: TextAlign.center,
                    style: textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            _VerificationStep.passed => AppCard(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.verificationSuccessTitle,
                    style: textTheme.titleLarge?.copyWith(
                      color: colors.success,
                    ),
                  ),
                  const SizedBox(height: BeautySpacing.space8),
                  Text(
                    l10n.verificationSuccessCaveat,
                    style: textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
            _VerificationStep.failed => AppCard(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l10n.verificationFailedTitle,
                    style: textTheme.titleLarge?.copyWith(color: colors.danger),
                  ),
                  const SizedBox(height: BeautySpacing.space8),
                  Text(
                    l10n.verificationFailedBody,
                    style: textTheme.bodyMedium,
                  ),
                  const SizedBox(height: BeautySpacing.space16),
                  AppButton(
                    label: l10n.verificationRetryCta,
                    onPressed: () =>
                        setState(() => _step = _VerificationStep.consent),
                  ),
                ],
              ),
            ),
            _VerificationStep.expired => AppCard(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l10n.verificationExpiredTitle,
                    style: textTheme.titleLarge?.copyWith(
                      color: colors.warning,
                    ),
                  ),
                  const SizedBox(height: BeautySpacing.space8),
                  Text(
                    l10n.verificationExpiredBody,
                    style: textTheme.bodyMedium,
                  ),
                  const SizedBox(height: BeautySpacing.space16),
                  AppButton(
                    label: l10n.verificationRetryCta,
                    onPressed: () =>
                        setState(() => _step = _VerificationStep.consent),
                  ),
                ],
              ),
            ),
          },
        ),
      ),
    );
  }
}
