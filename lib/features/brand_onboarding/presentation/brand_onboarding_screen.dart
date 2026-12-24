import 'package:beauty/core/format/phone.dart';
import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/form_fields.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/components/stepper_bars.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/brand_onboarding/data/brand_onboarding_repository.dart';
import 'package:beauty/features/brand_onboarding/domain/brand_onboarding_models.dart';
import 'package:beauty/features/onboarding/founder_code/founder_code_sheet.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

class BrandOnboardingScreen extends ConsumerStatefulWidget {
  const BrandOnboardingScreen({
    this.onBack,
    this.onPublished,
    this.onOpenManualBooking,
    this.onOpenShareLink,
    super.key,
  });

  final VoidCallback? onBack;
  final ValueChanged<BrandDraft>? onPublished;
  final ValueChanged<String>? onOpenManualBooking;
  final ValueChanged<String>? onOpenShareLink;

  @override
  ConsumerState<BrandOnboardingScreen> createState() =>
      _BrandOnboardingScreenState();
}

class _BrandOnboardingScreenState extends ConsumerState<BrandOnboardingScreen> {
  static final _slugPattern = RegExp(r'^[a-z0-9-]{3,40}$');
  final _uuid = const Uuid();

  AsyncViewStatus _status = AsyncViewStatus.loading;
  BrandOnboardingBootstrap? _bootstrap;
  BrandDraft? _draft;
  String? _branchId;
  bool _busy = false;
  bool _published = false;
  int _step = 0;
  String? _error;

  String _brandType = 'MAKEUP_ARTIST';
  final _nameCtrl = TextEditingController();
  final _slugCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _whatsappCtrl = TextEditingController();
  final _branchNameCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _serviceNameCtrl = TextEditingController();
  final _priceCtrl = TextEditingController(text: '1500');
  final _durationCtrl = TextEditingController(text: '60');
  final _depositValCtrl = TextEditingController(text: '0');
  final _cancelHoursCtrl = TextEditingController(text: '24');
  final _rescheduleHoursCtrl = TextEditingController(text: '12');
  final _policyNotesCtrl = TextEditingController();

  String? _selectedAreaId;
  String? _selectedCategoryId;
  bool _acceptsHome = true;
  String _depositMode = 'NONE';
  bool _requiresApproval = true;
  bool _logoReady = false;
  bool _coverReady = false;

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
    _branchNameCtrl.dispose();
    _addressCtrl.dispose();
    _serviceNameCtrl.dispose();
    _priceCtrl.dispose();
    _durationCtrl.dispose();
    _depositValCtrl.dispose();
    _cancelHoursCtrl.dispose();
    _rescheduleHoursCtrl.dispose();
    _policyNotesCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _status = AsyncViewStatus.loading;
      _error = null;
    });
    try {
      final data = await ref
          .read(brandOnboardingRepositoryProvider)
          .loadBootstrap();
      if (!mounted) return;
      final existing = data.existingDraft;
      if (existing != null) {
        _draft = existing;
        _brandType = existing.brandType;
        _nameCtrl.text = existing.name;
        _slugCtrl.text = existing.slug;
        _descCtrl.text = existing.description ?? '';
        _whatsappCtrl.text =
            existing.whatsappE164?.replaceFirst('+20', '') ?? '';
        _selectedAreaId = existing.primaryAreaId;
        _logoReady = existing.logoMediaId != null;
        _coverReady = existing.coverMediaId != null;
        _step = 2;
      }
      _selectedAreaId ??= data.areas.isNotEmpty ? data.areas.first.id : null;
      _selectedCategoryId ??= data.categories.isNotEmpty
          ? data.categories.first.id
          : null;
      setState(() {
        _bootstrap = data;
        _status = AsyncViewStatus.data;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _status = AsyncViewStatus.error);
    }
  }

  int _mapPublishErrorStep(String? key) {
    final text = (key ?? '').toUpperCase();
    if (text.contains('WHATSAPP') || text.contains('PHONE')) return 3;
    if (text.contains('BRANCH') || text.contains('AREA')) return 4;
    if (text.contains('SERVICE') || text.contains('RESOURCE')) return 5;
    if (text.contains('POLICY')) return 6;
    if (text.contains('NAME') || text.contains('SLUG')) return 1;
    return 7;
  }

  Future<void> _next() async {
    final l10n = AppLocalizations.of(context)!;
    final repo = ref.read(brandOnboardingRepositoryProvider);
    setState(() => _error = null);

    if (_step == 0) {
      setState(() => _step = 1);
      return;
    }

    if (_step == 1) {
      final name = _nameCtrl.text.trim();
      final slug = _slugCtrl.text.trim().toLowerCase();
      if (name.length < 2 || name.length > 100) {
        setState(() => _error = l10n.brandOnboardingNameInvalid);
        return;
      }
      if (!_slugPattern.hasMatch(slug)) {
        setState(() => _error = l10n.brandOnboardingSlugInvalid);
        return;
      }
      setState(() => _busy = true);
      if (_draft == null) {
        final created = await repo.createDraft(
          brandType: _brandType,
          name: name,
          slug: slug,
          intentId: _uuid.v4(),
        );
        if (!mounted) return;
        if (!created.isSuccess) {
          setState(() {
            _busy = false;
            _error = l10n.onboardingSaveFailed;
          });
          return;
        }
        _draft = created.value!;
      } else {
        final updated = await repo.updateBrand(
          brandId: _draft!.id,
          expectedVersion: _draft!.version,
          fields: {
            'name': name,
            'slug': slug,
            if (_descCtrl.text.trim().isNotEmpty)
              'description': _descCtrl.text.trim(),
          },
          intentId: _uuid.v4(),
        );
        if (!mounted) return;
        if (!updated.isSuccess) {
          setState(() {
            _busy = false;
            _error = l10n.onboardingSaveFailed;
          });
          return;
        }
        _draft = BrandDraft(
          id: _draft!.id,
          brandType: _draft!.brandType,
          name: name,
          slug: slug,
          status: _draft!.status,
          version: updated.value!,
          description: _descCtrl.text.trim(),
        );
      }
      setState(() {
        _busy = false;
        _step = 2;
      });
      return;
    }

    if (_step == 2) {
      setState(() => _step = 3);
      return;
    }

    if (_step == 3) {
      final raw = _whatsappCtrl.text.trim();
      String? e164;
      if (raw.isNotEmpty) {
        try {
          e164 = normalizeEgyptianMobile(raw);
        } on FormatException {
          setState(() => _error = l10n.authOtpErrorInvalidNumber);
          return;
        }
      }
      if (e164 != null && _draft != null) {
        setState(() => _busy = true);
        final res = await repo.updateBrand(
          brandId: _draft!.id,
          expectedVersion: _draft!.version,
          fields: {'whatsapp_e164': e164},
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
        _draft = BrandDraft(
          id: _draft!.id,
          brandType: _draft!.brandType,
          name: _draft!.name,
          slug: _draft!.slug,
          status: _draft!.status,
          version: res.value!,
          whatsappE164: e164,
        );
        setState(() => _busy = false);
      }
      setState(() => _step = 4);
      return;
    }

    if (_step == 4) {
      if (_branchNameCtrl.text.trim().isEmpty || _selectedAreaId == null) {
        setState(() => _error = l10n.brandOnboardingRequiredField);
        return;
      }
      setState(() => _busy = true);
      final res = await repo.upsertPrimaryBranch(
        brandId: _draft!.id,
        name: _branchNameCtrl.text.trim(),
        areaId: _selectedAreaId!,
        addressText: _addressCtrl.text.trim(),
        acceptsHomeService: _acceptsHome,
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
      _branchId = res.value!;
      final resourceType = _brandType == 'BEAUTY_CENTER' ? 'CHAIR' : 'PERSON';
      await repo.upsertDefaultResource(
        brandId: _draft!.id,
        branchId: _branchId!,
        resourceType: resourceType,
        name: _brandType == 'BEAUTY_CENTER' ? 'كرسي 1' : _nameCtrl.text.trim(),
        intentId: _uuid.v4(),
      );
      if (!mounted) return;
      setState(() {
        _busy = false;
        _step = 5;
      });
      return;
    }

    if (_step == 5) {
      final price = double.tryParse(_priceCtrl.text.trim());
      final duration = int.tryParse(_durationCtrl.text.trim());
      if (_serviceNameCtrl.text.trim().isEmpty || _selectedCategoryId == null) {
        setState(() => _error = l10n.brandOnboardingRequiredField);
        return;
      }
      if (price == null || price < 0) {
        setState(() => _error = l10n.brandOnboardingInvalidPrice);
        return;
      }
      if (duration == null || duration < 5 || duration > 600) {
        setState(() => _error = l10n.brandOnboardingInvalidDuration);
        return;
      }
      setState(() => _busy = true);
      final resourceType = _brandType == 'BEAUTY_CENTER' ? 'CHAIR' : 'PERSON';
      final res = await repo.upsertFirstService(
        brandId: _draft!.id,
        branchId: _branchId ?? '',
        categoryId: _selectedCategoryId!,
        name: _serviceNameCtrl.text.trim(),
        priceAmount: price,
        durationMin: duration,
        locationModes: ['IN_BRANCH', if (_acceptsHome) 'CLIENT_HOME'],
        depositMode: _depositMode,
        depositValue: double.tryParse(_depositValCtrl.text.trim()) ?? 0,
        requiresApproval: _requiresApproval,
        resourceType: resourceType,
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
        _step = 6;
      });
      return;
    }

    if (_step == 6) {
      setState(() => _busy = true);
      final res = await repo.publishPolicy(
        brandId: _draft!.id,
        freeCancelHours: int.tryParse(_cancelHoursCtrl.text.trim()) ?? 24,
        freeRescheduleHours:
            int.tryParse(_rescheduleHoursCtrl.text.trim()) ?? 12,
        depositInstructions: _policyNotesCtrl.text.trim(),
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
        _step = 7;
      });
      return;
    }

    if (_step == 7 && _draft != null) {
      setState(() => _busy = true);
      final res = await repo.publishBrand(
        brandId: _draft!.id,
        expectedVersion: _draft!.version,
        intentId: _uuid.v4(),
      );
      if (!mounted) return;
      if (!res.isSuccess) {
        final targetStep = _mapPublishErrorStep(res.error?.messageKey);
        setState(() {
          _busy = false;
          _step = targetStep;
          _error = l10n.brandOnboardingFixStepError;
        });
        return;
      }
      setState(() {
        _busy = false;
        _published = true;
      });
      widget.onPublished?.call(_draft!);
    }
  }

  void _openFounderSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (_) => FounderCodeSheet(targetRole: _brandType),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = BeautyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;

    if (_published && _draft != null) {
      return Scaffold(
        appBar: AppTopBar(
          title: l10n.brandOnboardingTitle,
          backLabel: l10n.designBack,
          onBack: widget.onBack,
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(BeautySpacing.gutter),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        l10n.brandOnboardingPublishedTitle,
                        style: textTheme.headlineSmall,
                      ),
                      const SizedBox(height: BeautySpacing.space8),
                      Text(l10n.brandOnboardingPublishedSubtitle),
                      const SizedBox(height: BeautySpacing.space12),
                      Text(
                        l10n.brandOnboardingTrustNotice,
                        style: textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: BeautySpacing.space16),
                AppButton(
                  label: l10n.brandOnboardingAddManualBooking,
                  onPressed: () => widget.onOpenManualBooking?.call(_draft!.id),
                ),
                const SizedBox(height: BeautySpacing.space12),
                AppButton(
                  label: l10n.brandOnboardingShareLinkCta,
                  variant: AppButtonVariant.outline,
                  onPressed: () => widget.onOpenShareLink?.call(_draft!.id),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final stepLabels = [
      l10n.brandOnboardingStepType,
      l10n.brandOnboardingStepIdentity,
      l10n.brandOnboardingStepMedia,
      l10n.brandOnboardingStepContact,
      l10n.brandOnboardingStepLocation,
      l10n.brandOnboardingStepService,
      l10n.brandOnboardingStepPolicy,
      l10n.brandOnboardingStepReview,
    ];

    return Scaffold(
      appBar: AppTopBar(
        title: l10n.brandOnboardingTitle,
        backLabel: l10n.designBack,
        onBack: widget.onBack,
      ),
      body: SafeArea(
        top: false,
        child: AsyncStateView<BrandOnboardingBootstrap>(
          status: _status,
          data: _bootstrap,
          onRetry: _load,
          dataBuilder: (context, data) => SingleChildScrollView(
            padding: const EdgeInsets.all(BeautySpacing.gutter),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                StepperBars(labels: stepLabels, currentStep: _step),
                const SizedBox(height: BeautySpacing.space16),
                if (data.existingDraft != null && _step == 2) ...[
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.surfaceAccent,
                      borderRadius: BeautyRadii.md,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(BeautySpacing.space12),
                      child: Text(l10n.brandOnboardingResumeBanner),
                    ),
                  ),
                  const SizedBox(height: BeautySpacing.space12),
                ],
                if (_error != null) ...[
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
                          _error!,
                          style: TextStyle(color: colors.danger),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: BeautySpacing.space12),
                ],
                AppCard(child: _buildStepBody(l10n, data)),
                const SizedBox(height: BeautySpacing.space20),
                Row(
                  children: [
                    if (_step > 0) ...[
                      Expanded(
                        child: AppButton(
                          label: l10n.brandOnboardingPrevious,
                          variant: AppButtonVariant.outline,
                          onPressed: _busy
                              ? null
                              : () => setState(() => _step -= 1),
                        ),
                      ),
                      const SizedBox(width: BeautySpacing.space12),
                    ],
                    Expanded(
                      child: AppButton(
                        label: _step == 7
                            ? l10n.brandOnboardingPublishCta
                            : l10n.brandOnboardingNext,
                        loading: _busy,
                        onPressed: _busy ? null : _next,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildStepBody(AppLocalizations l10n, BrandOnboardingBootstrap data) {
    final textTheme = Theme.of(context).textTheme;
    return switch (_step) {
      0 => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppButton(
            label: l10n.brandOnboardingTypeMuaTitle,
            variant: _brandType == 'MAKEUP_ARTIST'
                ? AppButtonVariant.primary
                : AppButtonVariant.outline,
            onPressed: () => setState(() => _brandType = 'MAKEUP_ARTIST'),
          ),
          const SizedBox(height: BeautySpacing.space8),
          Text(l10n.brandOnboardingTypeMuaDesc, style: textTheme.bodySmall),
          const SizedBox(height: BeautySpacing.space16),
          AppButton(
            label: l10n.brandOnboardingTypeCenterTitle,
            variant: _brandType == 'BEAUTY_CENTER'
                ? AppButtonVariant.primary
                : AppButtonVariant.outline,
            onPressed: () => setState(() => _brandType = 'BEAUTY_CENTER'),
          ),
          const SizedBox(height: BeautySpacing.space8),
          Text(l10n.brandOnboardingTypeCenterDesc, style: textTheme.bodySmall),
          const SizedBox(height: BeautySpacing.space16),
          AppButton(
            label: l10n.founderCodeTitle,
            variant: AppButtonVariant.ghost,
            onPressed: _openFounderSheet,
          ),
        ],
      ),
      1 => Column(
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
            helperText: l10n.brandOnboardingSlugHelper,
            textDirection: TextDirection.ltr,
          ),
          const SizedBox(height: BeautySpacing.space12),
          AppTextArea(
            label: l10n.brandOnboardingDescriptionLabel,
            controller: _descCtrl,
          ),
        ],
      ),
      2 => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.brandOnboardingDraftSaved, style: textTheme.bodyMedium),
          const SizedBox(height: BeautySpacing.space8),
          Text(l10n.brandOnboardingMediaHint, style: textTheme.bodySmall),
          const SizedBox(height: BeautySpacing.space12),
          Text(
            _logoReady
                ? '${l10n.brandOnboardingLogoLabel}: ${l10n.brandOnboardingImageReady}'
                : l10n.brandOnboardingLogoLabel,
          ),
          const SizedBox(height: BeautySpacing.space8),
          Text(
            _coverReady
                ? '${l10n.brandOnboardingCoverLabel}: ${l10n.brandOnboardingImageReady}'
                : l10n.brandOnboardingCoverLabel,
          ),
        ],
      ),
      3 => PhoneField(
        label: l10n.brandOnboardingWhatsappLabel,
        controller: _whatsappCtrl,
      ),
      4 => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppTextField(
            label: l10n.brandOnboardingBranchNameLabel,
            controller: _branchNameCtrl,
          ),
          const SizedBox(height: BeautySpacing.space12),
          AppSelect<String>(
            label: l10n.brandOnboardingAreaLabel,
            value: _selectedAreaId,
            options: {for (final a in data.areas) a.id: a.label},
            onChanged: (v) => setState(() => _selectedAreaId = v),
          ),
          const SizedBox(height: BeautySpacing.space12),
          AppTextField(
            label: l10n.brandOnboardingAddressLabel,
            controller: _addressCtrl,
          ),
          const SizedBox(height: BeautySpacing.space8),
          AppSwitch(
            label: l10n.brandOnboardingAcceptsHome,
            value: _acceptsHome,
            onChanged: (v) => setState(() => _acceptsHome = v),
          ),
        ],
      ),
      5 => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _brandType == 'BEAUTY_CENTER'
                ? l10n.brandOnboardingAutoResourceCenter
                : l10n.brandOnboardingAutoResourceMua,
            style: textTheme.bodySmall,
          ),
          const SizedBox(height: BeautySpacing.space12),
          AppTextField(
            label: l10n.brandOnboardingServiceNameLabel,
            controller: _serviceNameCtrl,
          ),
          const SizedBox(height: BeautySpacing.space12),
          AppSelect<String>(
            label: l10n.brandOnboardingCategoryLabel,
            value: _selectedCategoryId,
            options: {for (final c in data.categories) c.id: c.label},
            onChanged: (v) => setState(() => _selectedCategoryId = v),
          ),
          const SizedBox(height: BeautySpacing.space12),
          AppTextField(
            label: l10n.brandOnboardingPriceLabel,
            controller: _priceCtrl,
            keyboardType: TextInputType.number,
          ),
          const SizedBox(height: BeautySpacing.space12),
          AppTextField(
            label: l10n.brandOnboardingDurationLabel,
            controller: _durationCtrl,
            keyboardType: TextInputType.number,
          ),
          const SizedBox(height: BeautySpacing.space12),
          AppSelect<String>(
            label: l10n.brandOnboardingDepositModeLabel,
            value: _depositMode,
            options: {
              'NONE': l10n.brandOnboardingDepositNone,
              'FIXED': l10n.brandOnboardingDepositFixed,
              'PERCENT': l10n.brandOnboardingDepositPercent,
            },
            onChanged: (v) => setState(() => _depositMode = v ?? 'NONE'),
          ),
          if (_depositMode != 'NONE') ...[
            const SizedBox(height: BeautySpacing.space12),
            AppTextField(
              label: l10n.brandOnboardingDepositValueLabel,
              controller: _depositValCtrl,
              keyboardType: TextInputType.number,
            ),
          ],
          const SizedBox(height: BeautySpacing.space8),
          AppSwitch(
            label: l10n.brandOnboardingRequiresApproval,
            value: _requiresApproval,
            onChanged: (v) => setState(() => _requiresApproval = v),
          ),
        ],
      ),
      6 => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppTextField(
            label: l10n.brandOnboardingPolicyCancelLabel,
            controller: _cancelHoursCtrl,
            keyboardType: TextInputType.number,
          ),
          const SizedBox(height: BeautySpacing.space12),
          AppTextField(
            label: l10n.brandOnboardingPolicyRescheduleLabel,
            controller: _rescheduleHoursCtrl,
            keyboardType: TextInputType.number,
          ),
          const SizedBox(height: BeautySpacing.space12),
          AppTextArea(
            label: l10n.brandOnboardingPolicyInstructionsLabel,
            controller: _policyNotesCtrl,
          ),
        ],
      ),
      _ => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(_nameCtrl.text, style: textTheme.titleLarge),
          Text('@${_slugCtrl.text}', style: textTheme.bodySmall),
          const SizedBox(height: BeautySpacing.space12),
          Text(
            '${l10n.brandOnboardingBranchNameLabel}: ${_branchNameCtrl.text}',
          ),
          Text(
            '${l10n.brandOnboardingServiceNameLabel}: ${_serviceNameCtrl.text} — ${_priceCtrl.text} ج.م',
          ),
          const SizedBox(height: BeautySpacing.space16),
          Text(
            l10n.brandOnboardingTrustNotice,
            style: textTheme.bodySmall?.copyWith(
              color: BeautyTokens.of(context).onSurfaceVariant,
            ),
          ),
        ],
      ),
    };
  }
}
