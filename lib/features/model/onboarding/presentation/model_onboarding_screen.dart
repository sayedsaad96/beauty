import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/app_toast.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/model/onboarding/data/model_onboarding_repository.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

bool isModelAtLeast18(DateTime dob, {DateTime? now}) {
  final today = now ?? DateTime.now();
  var age = today.year - dob.year;
  if (today.month < dob.month ||
      (today.month == dob.month && today.day < dob.day)) {
    age--;
  }
  return age >= 18;
}

class ModelOnboardingScreen extends ConsumerStatefulWidget {
  const ModelOnboardingScreen({
    this.onCompleted,
    this.onBack,
    this.initialPhotoMediaId,
    this.nowProvider,
    super.key,
  });

  final VoidCallback? onCompleted;
  final VoidCallback? onBack;
  final String? initialPhotoMediaId;
  final DateTime Function()? nowProvider;

  @override
  ConsumerState<ModelOnboardingScreen> createState() =>
      _ModelOnboardingScreenState();
}

class _ModelOnboardingScreenState extends ConsumerState<ModelOnboardingScreen> {
  final _uuid = const Uuid();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();

  DateTime? _dob;
  bool _adultDeclared = false;
  bool _termsAccepted = false;
  late String? _photoMediaId = widget.initialPhotoMediaId;
  String? _termsDocId;
  bool _uploading = false;
  bool _submitting = false;
  bool _blockedUnder18 = false;
  ModelOnboardingResult? _result;

  @override
  void initState() {
    super.initState();
    _loadTermsDoc();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadTermsDoc() async {
    try {
      final id = await ref
          .read(modelOnboardingRepositoryProvider)
          .fetchActiveCollabTermsDocumentId();
      if (mounted) setState(() => _termsDocId = id);
    } catch (_) {
      // Keep null until retried or submitted.
    }
  }

  Future<void> _pickDob() async {
    final now = widget.nowProvider?.call() ?? DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: DateTime(now.year - 22, 1, 1),
      firstDate: DateTime(now.year - 90, 1, 1),
      lastDate: now,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _dob = picked;
      _blockedUnder18 = !isModelAtLeast18(picked, now: now);
    });
  }

  Future<void> _pickPhoto() async {
    if (_uploading) return;
    final picker = ImagePicker();
    final file = await picker.pickImage(source: ImageSource.gallery);
    if (file == null || !mounted) return;
    setState(() => _uploading = true);
    try {
      final bytes = await file.readAsBytes();
      final decoded = await decodeImageFromList(bytes);
      final res = await ref
          .read(modelOnboardingRepositoryProvider)
          .uploadProfilePhoto(
            sourceBytes: bytes,
            width: decoded.width,
            height: decoded.height,
            intentId: _uuid.v4(),
          );
      if (!mounted) return;
      setState(() => _uploading = false);
      if (res.isSuccess) {
        setState(() => _photoMediaId = res.value);
      } else {
        AppToast.show(
          context,
          res.error!.messageKey,
          tone: AppToastTone.danger,
        );
      }
    } catch (_) {
      if (!mounted) return;
      setState(() => _uploading = false);
      AppToast.show(
        context,
        AppLocalizations.of(context)!.designErrorMessage,
        tone: AppToastTone.danger,
      );
    }
  }

  String _formatIsoDate(DateTime dt) =>
      '${dt.year.toString().padLeft(4, '0')}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context)!;
    if (_submitting || _dob == null || _blockedUnder18) return;
    final name = _nameCtrl.text.trim();
    if (name.length < 2 ||
        !_adultDeclared ||
        !_termsAccepted ||
        _photoMediaId == null ||
        _termsDocId == null) {
      AppToast.show(
        context,
        l10n.designErrorMessage,
        tone: AppToastTone.danger,
      );
      return;
    }
    setState(() => _submitting = true);
    final res = await ref
        .read(modelOnboardingRepositoryProvider)
        .registerModel(
          displayName: name,
          dateOfBirthIso: _formatIsoDate(_dob!),
          termsDocumentId: _termsDocId!,
          profilePhotoMediaId: _photoMediaId!,
          intentId: _uuid.v4(),
        );
    if (!mounted) return;
    setState(() => _submitting = false);
    if (res.isSuccess) {
      setState(() => _result = res.value);
    } else {
      AppToast.show(context, res.error!.messageKey, tone: AppToastTone.danger);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = BeautyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppTopBar(
        title: l10n.modelOnboardingTitle,
        onBack: widget.onBack,
      ),
      body: SafeArea(
        top: false,
        child: _blockedUnder18
            ? Padding(
                padding: const EdgeInsets.all(BeautySpacing.gutter),
                child: AppCard(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Icon(
                        LucideIcons.shieldAlert,
                        size: 36,
                        color: colors.danger,
                      ),
                      const SizedBox(height: BeautySpacing.space12),
                      Text(
                        l10n.modelOnboardingUnder18Title,
                        style: textTheme.titleLarge,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: BeautySpacing.space8),
                      Text(
                        l10n.modelOnboardingUnder18Body,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: BeautySpacing.space16),
                      AppButton(
                        label: l10n.designBack,
                        variant: AppButtonVariant.outline,
                        onPressed: widget.onBack,
                      ),
                    ],
                  ),
                ),
              )
            : _result != null
            ? Padding(
                padding: const EdgeInsets.all(BeautySpacing.gutter),
                child: AppCard(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        l10n.modelOnboardingDoneTitle,
                        style: textTheme.headlineSmall,
                      ),
                      const SizedBox(height: BeautySpacing.space12),
                      Wrap(
                        spacing: BeautySpacing.space8,
                        runSpacing: BeautySpacing.space8,
                        children: [
                          _Badge(
                            label: l10n.modelOnboardingPhoneBadge,
                            positive: true,
                          ),
                          _Badge(
                            label: l10n.modelOnboardingPhotoPendingBadge,
                            positive: false,
                          ),
                        ],
                      ),
                      const SizedBox(height: BeautySpacing.space12),
                      Text(
                        l10n.modelOnboardingEligibilitySummary,
                        style: textTheme.bodyMedium,
                      ),
                      const SizedBox(height: BeautySpacing.space16),
                      AppButton(
                        label: l10n.modelOnboardingContinueCta,
                        onPressed: widget.onCompleted,
                      ),
                    ],
                  ),
                ),
              )
            : ListView(
                padding: const EdgeInsets.all(BeautySpacing.gutter),
                children: [
                  Text(
                    l10n.modelOnboardingNoSelfieNote,
                    style: textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: BeautySpacing.space16),
                  TextField(
                    controller: _nameCtrl,
                    decoration: InputDecoration(
                      labelText: l10n.modelOnboardingNameLabel,
                    ),
                  ),
                  const SizedBox(height: BeautySpacing.space12),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(l10n.modelOnboardingDobLabel),
                    subtitle: Text(
                      _dob == null
                          ? l10n.modelOnboardingPickDob
                          : _formatIsoDate(_dob!),
                    ),
                    trailing: const ExcludeSemantics(
                      child: Icon(LucideIcons.calendar),
                    ),
                    onTap: _pickDob,
                  ),
                  const SizedBox(height: BeautySpacing.space8),
                  AppButton(
                    label: _photoMediaId != null
                        ? l10n.modelOnboardingPhotoReady
                        : l10n.modelOnboardingPickPhotoCta,
                    variant: _photoMediaId != null
                        ? AppButtonVariant.secondary
                        : AppButtonVariant.outline,
                    loading: _uploading,
                    onPressed: _pickPhoto,
                  ),
                  const SizedBox(height: BeautySpacing.space12),
                  TextField(
                    controller: _emailCtrl,
                    keyboardType: TextInputType.emailAddress,
                    decoration: InputDecoration(
                      labelText: l10n.modelOnboardingEmailOptional,
                    ),
                  ),
                  const SizedBox(height: BeautySpacing.space8),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _adultDeclared,
                    title: Text(l10n.modelOnboardingAdultDecl),
                    onChanged: (v) =>
                        setState(() => _adultDeclared = v ?? false),
                  ),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _termsAccepted,
                    title: Text(l10n.modelOnboardingTermsDecl),
                    onChanged: (v) =>
                        setState(() => _termsAccepted = v ?? false),
                  ),
                  const SizedBox(height: BeautySpacing.space16),
                  AppButton(
                    label: l10n.modelOnboardingSubmitCta,
                    loading: _submitting,
                    onPressed: _submit,
                  ),
                ],
              ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.label, required this.positive});

  final String label;
  final bool positive;

  @override
  Widget build(BuildContext context) {
    final colors = BeautyTokens.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: positive ? colors.successContainer : colors.warningContainer,
        borderRadius: BeautyRadii.pill,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: BeautySpacing.space12,
          vertical: BeautySpacing.space4,
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelSmall
              ?.copyWith(color: positive ? colors.success : colors.warning),
        ),
      ),
    );
  }
}
