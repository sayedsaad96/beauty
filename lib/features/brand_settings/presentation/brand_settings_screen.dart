import 'package:beauty/core/format/phone.dart';
import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/app_toast.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/form_fields.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/brand_settings/data/brand_settings_repository.dart';
import 'package:beauty/features/brand_settings/domain/brand_settings_models.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

class BrandSettingsScreen extends ConsumerStatefulWidget {
  const BrandSettingsScreen({required this.brandId, this.onBack, super.key});

  final String brandId;
  final VoidCallback? onBack;

  @override
  ConsumerState<BrandSettingsScreen> createState() =>
      _BrandSettingsScreenState();
}

class _BrandSettingsScreenState extends ConsumerState<BrandSettingsScreen> {
  final _uuid = const Uuid();
  final _nameCtrl = TextEditingController();
  final _slugCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _whatsappCtrl = TextEditingController();
  final _cancelCtrl = TextEditingController();
  final _rescheduleCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  AsyncViewStatus _status = AsyncViewStatus.loading;
  BrandSettingsModel? _model;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _slugCtrl.dispose();
    _descCtrl.dispose();
    _whatsappCtrl.dispose();
    _cancelCtrl.dispose();
    _rescheduleCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _status = AsyncViewStatus.loading;
      _error = null;
    });
    try {
      final data = await ref
          .read(brandSettingsRepositoryProvider)
          .fetchSettings(widget.brandId);
      if (!mounted) return;
      if (!data.canManageSettings) {
        setState(() {
          _model = data;
          _status = AsyncViewStatus.forbidden;
        });
        return;
      }
      _nameCtrl.text = data.name;
      _slugCtrl.text = data.slug;
      _descCtrl.text = data.description ?? '';
      _whatsappCtrl.text = data.whatsappE164?.replaceFirst('+20', '') ?? '';
      _cancelCtrl.text = '${data.freeCancelHours}';
      _rescheduleCtrl.text = '${data.freeRescheduleHours}';
      _notesCtrl.text = data.depositInstructions ?? '';
      setState(() {
        _model = data;
        _status = AsyncViewStatus.data;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _status = AsyncViewStatus.error);
    }
  }

  Future<void> _saveIdentity() async {
    final model = _model;
    if (model == null || _busy) return;
    final l10n = AppLocalizations.of(context)!;
    String? e164;
    if (_whatsappCtrl.text.trim().isNotEmpty) {
      try {
        e164 = normalizeEgyptianMobile(_whatsappCtrl.text.trim());
      } on FormatException {
        setState(() => _error = l10n.authOtpErrorInvalidNumber);
        return;
      }
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final res = await ref
        .read(brandSettingsRepositoryProvider)
        .updateIdentity(
          brandId: model.id,
          expectedVersion: model.version,
          fields: {
            'name': _nameCtrl.text.trim(),
            if (model.slugEditable) 'slug': _slugCtrl.text.trim().toLowerCase(),
            'description': _descCtrl.text.trim().isEmpty
                ? null
                : _descCtrl.text.trim(),
            'whatsapp_e164': e164,
          },
          intentId: _uuid.v4(),
        );
    if (!mounted) return;
    if (!res.isSuccess) {
      setState(() {
        _busy = false;
        _error = l10n.onboardingSaveFailed;
      });
      return;
    }
    setState(() {
      _busy = false;
      _model = model.copyWith(name: _nameCtrl.text.trim(), version: res.value);
    });
    AppToast.show(
      context,
      l10n.brandSettingsSavedToast,
      tone: AppToastTone.success,
    );
  }

  Future<void> _togglePublish() async {
    final model = _model;
    if (model == null || _busy) return;
    final l10n = AppLocalizations.of(context)!;
    final publish = !model.isPublished;
    setState(() {
      _busy = true;
      _error = null;
    });
    final res = await ref
        .read(brandSettingsRepositoryProvider)
        .setBrandPublished(
          brandId: model.id,
          expectedVersion: model.version,
          publish: publish,
          intentId: _uuid.v4(),
        );
    if (!mounted) return;
    if (!res.isSuccess) {
      setState(() {
        _busy = false;
        _error = l10n.onboardingSaveFailed;
      });
      return;
    }
    setState(() {
      _busy = false;
      _model = model.copyWith(
        brandStatus: publish ? 'PUBLISHED' : 'PAUSED',
        version: res.value,
      );
    });
  }

  Future<void> _publishPolicy() async {
    final model = _model;
    if (model == null || _busy) return;
    final l10n = AppLocalizations.of(context)!;
    setState(() {
      _busy = true;
      _error = null;
    });
    final res = await ref
        .read(brandSettingsRepositoryProvider)
        .publishPolicyVersion(
          brandId: model.id,
          freeCancelHours: int.tryParse(_cancelCtrl.text.trim()) ?? 24,
          freeRescheduleHours: int.tryParse(_rescheduleCtrl.text.trim()) ?? 12,
          depositInstructions: _notesCtrl.text.trim(),
          intentId: _uuid.v4(),
        );
    if (!mounted) return;
    if (!res.isSuccess) {
      setState(() {
        _busy = false;
        _error = l10n.onboardingSaveFailed;
      });
      return;
    }
    setState(() {
      _busy = false;
      _model = model.copyWith(policyVersion: res.value);
    });
    AppToast.show(
      context,
      l10n.brandSettingsSavedToast,
      tone: AppToastTone.success,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppTopBar(
        title: l10n.brandSettingsTitle,
        backLabel: l10n.designBack,
        onBack: widget.onBack,
      ),
      body: SafeArea(
        top: false,
        child: AsyncStateView<BrandSettingsModel>(
          status: _status,
          data: _model,
          onRetry: _load,
          dataBuilder: (context, model) => ListView(
            padding: const EdgeInsets.all(BeautySpacing.gutter),
            children: [
              if (_error != null) ...[
                Text(
                  _error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
                const SizedBox(height: BeautySpacing.space12),
              ],
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppTextField(
                      label: l10n.brandOnboardingNameLabel,
                      controller: _nameCtrl,
                    ),
                    const SizedBox(height: BeautySpacing.space12),
                    AppTextField(
                      label: l10n.brandOnboardingSlugLabel,
                      controller: _slugCtrl,
                      enabled: model.slugEditable,
                      textDirection: TextDirection.ltr,
                      helperText: model.slugEditable
                          ? l10n.brandOnboardingSlugHelper
                          : l10n.brandSettingsSlugReadOnly,
                    ),
                    const SizedBox(height: BeautySpacing.space12),
                    AppTextArea(
                      label: l10n.brandOnboardingDescriptionLabel,
                      controller: _descCtrl,
                    ),
                    const SizedBox(height: BeautySpacing.space12),
                    PhoneField(
                      label: l10n.brandOnboardingWhatsappLabel,
                      controller: _whatsappCtrl,
                    ),
                    const SizedBox(height: BeautySpacing.space16),
                    AppButton(
                      label: l10n.brandSettingsSaveIdentity,
                      loading: _busy,
                      onPressed: _busy ? null : _saveIdentity,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: BeautySpacing.space16),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l10n.brandSettingsPublishState,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: BeautySpacing.space8),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: model.isPublished
                              ? BeautyTokens.of(context).successContainer
                              : BeautyTokens.of(context).warningContainer,
                          borderRadius: BeautyRadii.pill,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: BeautySpacing.space12,
                            vertical: BeautySpacing.space4,
                          ),
                          child: Text(
                            model.brandStatus,
                            style: Theme.of(context).textTheme.labelSmall
                                ?.copyWith(
                                  color: model.isPublished
                                      ? BeautyTokens.of(context).success
                                      : BeautyTokens.of(context).warning,
                                ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: BeautySpacing.space12),
                    AppButton(
                      label: model.isPublished
                          ? l10n.brandSettingsPauseCta
                          : l10n.brandSettingsResumeCta,
                      variant: model.isPublished
                          ? AppButtonVariant.outline
                          : AppButtonVariant.primary,
                      onPressed: _busy ? null : _togglePublish,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: BeautySpacing.space16),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      '${l10n.brandSettingsPolicySection} (v${model.policyVersion})',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: BeautySpacing.space12),
                    AppTextField(
                      label: l10n.brandOnboardingPolicyCancelLabel,
                      controller: _cancelCtrl,
                      keyboardType: TextInputType.number,
                    ),
                    const SizedBox(height: BeautySpacing.space12),
                    AppTextField(
                      label: l10n.brandOnboardingPolicyRescheduleLabel,
                      controller: _rescheduleCtrl,
                      keyboardType: TextInputType.number,
                    ),
                    const SizedBox(height: BeautySpacing.space12),
                    AppTextArea(
                      label: l10n.brandOnboardingPolicyInstructionsLabel,
                      controller: _notesCtrl,
                    ),
                    const SizedBox(height: BeautySpacing.space12),
                    AppButton(
                      label: l10n.brandSettingsPublishPolicy,
                      variant: AppButtonVariant.secondary,
                      onPressed: _busy ? null : _publishPolicy,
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
