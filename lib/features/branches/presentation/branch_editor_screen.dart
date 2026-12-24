import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/app_toast.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/form_fields.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/branches/data/branches_repository.dart';
import 'package:beauty/features/branches/domain/branch_models.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

class BranchEditorScreen extends ConsumerStatefulWidget {
  const BranchEditorScreen({
    required this.brandId,
    required this.areas,
    this.initial,
    this.onSaved,
    this.onBack,
    super.key,
  });

  final String brandId;
  final Map<String, String> areas;
  final BranchModel? initial;
  final VoidCallback? onSaved;
  final VoidCallback? onBack;

  @override
  ConsumerState<BranchEditorScreen> createState() => _BranchEditorScreenState();
}

class _BranchEditorScreenState extends ConsumerState<BranchEditorScreen> {
  final _uuid = const Uuid();
  late final _nameCtrl = TextEditingController(
    text: widget.initial?.name ?? '',
  );
  late final _addressCtrl = TextEditingController(
    text: widget.initial?.addressText ?? '',
  );
  late String? _areaId =
      widget.initial?.areaId ??
      (widget.areas.isNotEmpty ? widget.areas.keys.first : null);
  late bool _acceptsHome = widget.initial?.acceptsHomeService ?? false;
  late String _status = widget.initial?.status ?? 'ACTIVE';
  late List<WorkingInterval> _intervals =
      widget.initial?.intervals.isNotEmpty == true
      ? List.of(widget.initial!.intervals)
      : const [
          WorkingInterval(weekday: 6, opensAt: '10:00', closesAt: '18:00'),
        ];
  late List<CoverageZone> _zones = List.of(widget.initial?.zones ?? const []);

  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _addressCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context)!;
    if (_nameCtrl.text.trim().isEmpty) {
      setState(() => _error = l10n.brandOnboardingRequiredField);
      return;
    }
    if (hasOverlappingIntervals(_intervals)) {
      setState(() => _error = l10n.branchesHoursOverlapError);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final repo = ref.read(branchesRepositoryProvider);
    final res = await repo.upsertBranch(
      brandId: widget.brandId,
      branchId: widget.initial?.id,
      name: _nameCtrl.text.trim(),
      areaId: _areaId,
      addressText: _addressCtrl.text.trim(),
      isPrimary: widget.initial?.isPrimary ?? false,
      status: _status,
      acceptsHomeService: _acceptsHome,
      intentId: _uuid.v4(),
    );
    if (!mounted) return;
    if (!res.isSuccess) {
      setState(() {
        _saving = false;
        _error = res.error?.code == 'QUOTA_EXCEEDED'
            ? l10n.branchesQuotaExceeded
            : l10n.onboardingSaveFailed;
      });
      return;
    }
    final branchId = res.value!;
    final hoursRes = await repo.setHours(
      brandId: widget.brandId,
      branchId: branchId,
      intervals: _intervals,
      intentId: _uuid.v4(),
    );
    if (!mounted) return;
    if (!hoursRes.isSuccess) {
      setState(() {
        _saving = false;
        _error = l10n.branchesHoursOverlapError;
      });
      return;
    }
    if (_acceptsHome && _zones.isNotEmpty) {
      await repo.setCoverage(
        brandId: widget.brandId,
        branchId: branchId,
        zones: _zones,
        intentId: _uuid.v4(),
      );
    }
    if (!mounted) return;
    setState(() => _saving = false);
    AppToast.show(context, l10n.branchesSavedToast, tone: AppToastTone.success);
    widget.onSaved?.call();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = BeautyTokens.of(context);
    return Scaffold(
      appBar: AppTopBar(
        title: widget.initial == null
            ? l10n.branchesAddCta
            : l10n.branchesTitle,
        backLabel: l10n.designBack,
        onBack: widget.onBack,
      ),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.all(BeautySpacing.gutter),
          children: [
            Text(
              l10n.branchesTimezoneNote,
              style: Theme.of(context).textTheme.bodySmall
                  ?.copyWith(color: colors.onSurfaceVariant),
            ),
            const SizedBox(height: BeautySpacing.space12),
            if (_error != null) ...[
              DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.dangerContainer,
                  borderRadius: BeautyRadii.md,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(BeautySpacing.space12),
                  child: Text(_error!, style: TextStyle(color: colors.danger)),
                ),
              ),
              const SizedBox(height: BeautySpacing.space12),
            ],
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppTextField(
                    label: l10n.brandOnboardingBranchNameLabel,
                    controller: _nameCtrl,
                  ),
                  const SizedBox(height: BeautySpacing.space12),
                  if (widget.areas.isNotEmpty)
                    AppSelect<String>(
                      label: l10n.brandOnboardingAreaLabel,
                      value: _areaId,
                      options: widget.areas,
                      onChanged: (v) => setState(() => _areaId = v),
                    ),
                  const SizedBox(height: BeautySpacing.space12),
                  AppTextField(
                    label: l10n.brandOnboardingAddressLabel,
                    controller: _addressCtrl,
                  ),
                  const SizedBox(height: BeautySpacing.space8),
                  AppSelect<String>(
                    label: l10n.brandSettingsPublishState,
                    value: _status,
                    options: const {'ACTIVE': 'ACTIVE', 'INACTIVE': 'INACTIVE'},
                    onChanged: (v) => setState(() => _status = v ?? 'ACTIVE'),
                  ),
                  AppSwitch(
                    label: l10n.brandOnboardingAcceptsHome,
                    value: _acceptsHome,
                    onChanged: (v) => setState(() => _acceptsHome = v),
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
                    l10n.branchesHoursSection,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: BeautySpacing.space8),
                  for (var i = 0; i < _intervals.length; i++)
                    Padding(
                      padding: const EdgeInsets.only(
                        bottom: BeautySpacing.space8,
                      ),
                      child: Text(
                        'اليوم ${_intervals[i].weekday}: ${_intervals[i].opensAt} – ${_intervals[i].closesAt}',
                      ),
                    ),
                  AppButton(
                    label: l10n.branchesAddInterval,
                    variant: AppButtonVariant.outline,
                    onPressed: () => setState(() {
                      _intervals = [
                        ..._intervals,
                        const WorkingInterval(
                          weekday: 6,
                          opensAt: '19:00',
                          closesAt: '22:00',
                        ),
                      ];
                    }),
                  ),
                ],
              ),
            ),
            if (_acceptsHome && widget.areas.isNotEmpty) ...[
              const SizedBox(height: BeautySpacing.space16),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l10n.branchesCoverageSection,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: BeautySpacing.space8),
                    for (final zone in _zones)
                      Text(
                        '${widget.areas[zone.areaId] ?? zone.areaId} — ${zone.travelFee} ج.م / ${zone.travelBufferMin} د',
                      ),
                    AppButton(
                      label: l10n.branchesAddCoverage,
                      variant: AppButtonVariant.outline,
                      onPressed: () => setState(() {
                        final areaKey = widget.areas.keys.first;
                        _zones = [
                          ..._zones,
                          CoverageZone(
                            areaId: areaKey,
                            travelFee: 100,
                            travelBufferMin: 30,
                          ),
                        ];
                      }),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: BeautySpacing.space16),
            AppButton(
              label: l10n.designSave,
              loading: _saving,
              onPressed: _saving ? null : _save,
            ),
          ],
        ),
      ),
    );
  }
}
