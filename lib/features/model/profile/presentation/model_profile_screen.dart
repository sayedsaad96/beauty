import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/app_toast.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/model/profile/data/model_profile_repository.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

class ModelProfileScreen extends ConsumerStatefulWidget {
  const ModelProfileScreen({
    this.onOpenOpenCall,
    this.onStartVerification,
    this.onOpenAccount,
    this.onBack,
    super.key,
  });

  final VoidCallback? onOpenOpenCall;
  final VoidCallback? onStartVerification;
  final VoidCallback? onOpenAccount;
  final VoidCallback? onBack;

  @override
  ConsumerState<ModelProfileScreen> createState() => _ModelProfileScreenState();
}

class _ModelProfileScreenState extends ConsumerState<ModelProfileScreen> {
  final _uuid = const Uuid();
  final _nameCtrl = TextEditingController();
  final _bioCtrl = TextEditingController();
  final _workTypesCtrl = TextEditingController();

  AsyncViewStatus _status = AsyncViewStatus.loading;
  ModelProfileData? _data;
  bool _directoryVisible = false;
  String? _compPref;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _bioCtrl.dispose();
    _workTypesCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _status = AsyncViewStatus.loading);
    try {
      final data = await ref
          .read(modelProfileRepositoryProvider)
          .fetchProfile();
      if (!mounted) return;
      _nameCtrl.text = data.displayName;
      _bioCtrl.text = data.bio ?? '';
      _workTypesCtrl.text = data.workTypes.join(', ');
      setState(() {
        _data = data;
        _directoryVisible = data.directoryVisible;
        _compPref = data.compensationPreference;
        _status = AsyncViewStatus.data;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _status = AsyncViewStatus.error);
    }
  }

  Future<void> _save(ModelProfileData current) async {
    if (_saving) return;
    setState(() => _saving = true);
    final workTypes = _workTypesCtrl.text
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList(growable: false);
    final res = await ref
        .read(modelProfileRepositoryProvider)
        .updateProfile(
          current: current,
          displayName: _nameCtrl.text,
          bio: _bioCtrl.text,
          workTypes: workTypes,
          compensationPreference: _compPref,
          directoryVisible: _directoryVisible,
          intentId: _uuid.v4(),
        );
    if (!mounted) return;
    setState(() => _saving = false);
    final l10n = AppLocalizations.of(context)!;
    if (res.isSuccess) {
      AppToast.show(
        context,
        l10n.modelProfileSavedToast,
        tone: AppToastTone.success,
      );
      await _load();
    } else {
      AppToast.show(context, res.error!.messageKey, tone: AppToastTone.danger);
    }
  }

  Future<void> _shareLink(ModelProfileData data) async {
    final res = await ref
        .read(modelProfileRepositoryProvider)
        .createShareLink(userId: data.userId, intentId: _uuid.v4());
    if (!mounted) return;
    final l10n = AppLocalizations.of(context)!;
    if (res.isSuccess) {
      await Clipboard.setData(ClipboardData(text: res.value!));
      if (!mounted) return;
      AppToast.show(
        context,
        l10n.modelProfileShareLinkCopied,
        tone: AppToastTone.success,
      );
    } else {
      AppToast.show(context, res.error!.messageKey, tone: AppToastTone.danger);
    }
  }

  void _showBadgeExplanation(String title, String body) {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(BeautySpacing.gutter),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: Theme.of(ctx).textTheme.titleLarge),
              const SizedBox(height: BeautySpacing.space8),
              Text(body, style: Theme.of(ctx).textTheme.bodyMedium),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = BeautyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppTopBar(title: l10n.modelProfileTitle, onBack: widget.onBack),
      body: SafeArea(
        top: false,
        child: AsyncStateView<ModelProfileData>(
          status: _status,
          data: _data,
          onRetry: _load,
          dataBuilder: (context, data) => ListView(
            padding: const EdgeInsets.all(BeautySpacing.gutter),
            children: [
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      l10n.modelProfileBadgesTitle,
                      style: textTheme.titleSmall,
                    ),
                    const SizedBox(height: BeautySpacing.space8),
                    Wrap(
                      spacing: BeautySpacing.space8,
                      runSpacing: BeautySpacing.space8,
                      children: [
                        ActionChip(
                          label: Text(l10n.modelOnboardingPhoneBadge),
                          onPressed: () => _showBadgeExplanation(
                            l10n.modelOnboardingPhoneBadge,
                            l10n.modelOnboardingEligibilitySummary,
                          ),
                        ),
                        ActionChip(
                          label: Text(
                            data.verificationStatus == 'PASSED'
                                ? l10n.modelCollabsPhotoVerifiedLabel
                                : l10n.modelOnboardingPhotoPendingBadge,
                          ),
                          onPressed: () => _showBadgeExplanation(
                            l10n.modelCollabsPhotoVerifiedLabel,
                            l10n.verificationSuccessCaveat,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: BeautySpacing.space8),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: colors.surfaceMuted,
                        borderRadius: BeautyRadii.sm,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(BeautySpacing.space8),
                        child: Text(
                          data.eligibilityState,
                          style: textTheme.labelSmall,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: BeautySpacing.space12),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    TextField(
                      controller: _nameCtrl,
                      decoration: InputDecoration(
                        labelText: l10n.modelOnboardingNameLabel,
                      ),
                    ),
                    const SizedBox(height: BeautySpacing.space12),
                    TextField(
                      controller: _bioCtrl,
                      maxLines: 3,
                      decoration: InputDecoration(
                        labelText: l10n.modelProfileBioLabel,
                      ),
                    ),
                    const SizedBox(height: BeautySpacing.space12),
                    TextField(
                      controller: _workTypesCtrl,
                      decoration: InputDecoration(
                        labelText: l10n.modelProfileWorkTypesLabel,
                      ),
                    ),
                    const SizedBox(height: BeautySpacing.space8),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(l10n.modelProfileDirectoryVisible),
                      value: _directoryVisible,
                      onChanged: (v) => setState(() => _directoryVisible = v),
                    ),
                    const SizedBox(height: BeautySpacing.space12),
                    AppButton(
                      label: l10n.designSave,
                      loading: _saving,
                      onPressed: () => _save(data),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: BeautySpacing.space12),
              if (widget.onOpenOpenCall != null)
                AppButton(
                  label: l10n.modelProfileOpenCallCta,
                  variant: AppButtonVariant.outline,
                  onPressed: widget.onOpenOpenCall,
                ),
              const SizedBox(height: BeautySpacing.space8),
              if (widget.onStartVerification != null)
                AppButton(
                  label: l10n.modelProfileVerifyEarlyCta,
                  variant: AppButtonVariant.outline,
                  onPressed: widget.onStartVerification,
                ),
              const SizedBox(height: BeautySpacing.space8),
              AppButton(
                label: l10n.modelProfileShareLinkCta,
                variant: AppButtonVariant.outline,
                onPressed: () => _shareLink(data),
              ),
              if (widget.onOpenAccount != null) ...[
                const SizedBox(height: BeautySpacing.space8),
                AppButton(
                  label: l10n.modelProfileAccountSettingsCta,
                  variant: AppButtonVariant.ghost,
                  onPressed: widget.onOpenAccount,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
