import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/app_toast.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/components/stepper_bars.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/collab_business/castings/data/castings_repository.dart';
import 'package:beauty/features/collab_business/castings/domain/casting_models.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

class CastingEditorScreen extends ConsumerStatefulWidget {
  const CastingEditorScreen({
    required this.brandId,
    this.existing,
    this.initialVisibility = 'PUBLIC_PROFESSIONAL',
    this.onCompleted,
    this.onBack,
    super.key,
  });

  final String brandId;
  final BrandCastingItem? existing;
  final String initialVisibility;
  final VoidCallback? onCompleted;
  final VoidCallback? onBack;

  @override
  ConsumerState<CastingEditorScreen> createState() =>
      _CastingEditorScreenState();
}

class _CastingEditorScreenState extends ConsumerState<CastingEditorScreen> {
  final _uuid = const Uuid();
  late final _titleCtrl = TextEditingController(
    text: widget.existing?.title ?? '',
  );
  late final _descCtrl = TextEditingController(
    text: widget.existing?.description ?? '',
  );
  late final _workTypeCtrl = TextEditingController(
    text: widget.existing?.workType ?? '',
  );
  late final _venueNameCtrl = TextEditingController(
    text: widget.existing?.venueName ?? '',
  );
  late final _venueAddrCtrl = TextEditingController(
    text: widget.existing?.venueAddressText ?? '',
  );
  late final _slotsCtrl = TextEditingController(
    text: '${widget.existing?.modelSlots ?? 1}',
  );
  late final _compSummaryCtrl = TextEditingController(
    text: widget.existing?.compensationSummary ?? '',
  );

  AsyncViewStatus _status = AsyncViewStatus.loading;
  CastingEditorLookups? _lookups;
  int _step = 0;
  bool _submitting = false;

  late String _venueType = widget.existing?.venueType ?? 'STUDIO';
  late String _compType = widget.existing?.compensationType ?? 'PAID';
  late String _visibility =
      widget.existing?.visibility ?? widget.initialVisibility;
  String? _branchId;
  String? _areaId;
  String? _resourceId;
  late DateTime _startsAt =
      widget.existing?.startsAt ??
      DateTime.now().toUtc().add(const Duration(days: 3));
  late DateTime _endsAt =
      widget.existing?.endsAt ??
      DateTime.now().toUtc().add(const Duration(days: 3, hours: 3));

  @override
  void initState() {
    super.initState();
    _loadLookups();
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _workTypeCtrl.dispose();
    _venueNameCtrl.dispose();
    _venueAddrCtrl.dispose();
    _slotsCtrl.dispose();
    _compSummaryCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadLookups() async {
    setState(() => _status = AsyncViewStatus.loading);
    try {
      final lookups = await ref
          .read(castingsRepositoryProvider)
          .fetchEditorLookups(widget.brandId);
      if (!mounted) return;
      setState(() {
        _lookups = lookups;
        _branchId =
            widget.existing?.branchId ??
            (lookups.branches.isNotEmpty ? lookups.branches.first.id : null);
        _areaId =
            widget.existing?.areaId ??
            (lookups.areas.isNotEmpty ? lookups.areas.first.id : null);
        _status = AsyncViewStatus.data;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _status = AsyncViewStatus.error);
    }
  }

  Future<void> _pickDateTime({required bool isStart}) async {
    final base = isStart ? _startsAt.toLocal() : _endsAt.toLocal();
    final date = await showDatePicker(
      context: context,
      initialDate: base,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(base),
    );
    if (time == null || !mounted) return;
    final combined = DateTime(
      date.year,
      date.month,
      date.day,
      time.hour,
      time.minute,
    ).toUtc();
    setState(() {
      if (isStart) {
        _startsAt = combined;
        if (!_endsAt.isAfter(_startsAt)) {
          _endsAt = _startsAt.add(const Duration(hours: 2));
        }
      } else {
        _endsAt = combined;
      }
    });
  }

  Future<void> _submit({required bool draftOnly}) async {
    final l10n = AppLocalizations.of(context)!;
    if (_branchId == null || _areaId == null || _submitting) return;
    final slots = int.tryParse(_slotsCtrl.text.trim()) ?? 0;
    if (_titleCtrl.text.trim().isEmpty ||
        _descCtrl.text.trim().isEmpty ||
        _workTypeCtrl.text.trim().isEmpty ||
        _venueNameCtrl.text.trim().isEmpty ||
        _venueAddrCtrl.text.trim().isEmpty ||
        _compSummaryCtrl.text.trim().isEmpty ||
        slots < 1 ||
        !_endsAt.isAfter(_startsAt)) {
      AppToast.show(
        context,
        l10n.designErrorMessage,
        tone: AppToastTone.danger,
      );
      return;
    }

    setState(() => _submitting = true);
    final res = await ref
        .read(castingsRepositoryProvider)
        .saveOrPublish(
          payload: CastingDraftPayload(
            brandId: widget.brandId,
            branchId: _branchId!,
            areaId: _areaId!,
            title: _titleCtrl.text,
            description: _descCtrl.text,
            workType: _workTypeCtrl.text,
            venueType: _venueType,
            venueName: _venueNameCtrl.text,
            venueAddressText: _venueAddrCtrl.text,
            startsAt: _startsAt,
            endsAt: _endsAt,
            modelSlots: slots,
            compensationType: _compType,
            compensationSummary: _compSummaryCtrl.text,
            visibility: _visibility,
            draftOnly: draftOnly,
            resources: _resourceId == null
                ? const []
                : [
                    {'resource_id': _resourceId, 'units': 1},
                  ],
          ),
          castingId: widget.existing?.id,
          expectedVersion: widget.existing?.version,
          intentId: _uuid.v4(),
        );
    if (!mounted) return;
    setState(() => _submitting = false);
    if (res.isSuccess) {
      AppToast.show(
        context,
        draftOnly ? l10n.castingsSavedToast : l10n.castingsPublishedToast,
        tone: AppToastTone.success,
      );
      widget.onCompleted?.call();
    } else {
      final msg = res.error!.code == 'QUOTA_EXCEEDED'
          ? l10n.castingsQuotaExceeded
          : res.error!.messageKey;
      AppToast.show(context, msg, tone: AppToastTone.danger);
    }
  }

  String _venueLabel(AppLocalizations l10n, String value) => switch (value) {
    'SALON_PREMISES' => l10n.castingsVenueSalon,
    'PROFESSIONAL_VENUE' => l10n.castingsVenueProfessional,
    _ => l10n.castingsVenueStudio,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppTopBar(
        title: widget.existing == null
            ? l10n.castingsCreateCta
            : l10n.castingsEditTitle,
        onBack: widget.onBack,
      ),
      body: SafeArea(
        top: false,
        child: AsyncStateView<CastingEditorLookups>(
          status: _status,
          data: _lookups,
          onRetry: _loadLookups,
          dataBuilder: (context, lookups) => ListView(
            padding: const EdgeInsets.all(BeautySpacing.gutter),
            children: [
              StepperBars(
                labels: [
                  l10n.castingsStepIdea,
                  l10n.castingsStepVenue,
                  l10n.castingsStepTerms,
                ],
                currentStep: _step,
              ),
              const SizedBox(height: BeautySpacing.space16),
              if (_step == 0) ...[
                TextField(
                  controller: _titleCtrl,
                  decoration: InputDecoration(
                    labelText: l10n.castingsTitleLabel,
                  ),
                ),
                const SizedBox(height: BeautySpacing.space12),
                TextField(
                  controller: _descCtrl,
                  maxLines: 4,
                  decoration: InputDecoration(
                    labelText: l10n.castingsDescriptionLabel,
                  ),
                ),
                const SizedBox(height: BeautySpacing.space12),
                TextField(
                  controller: _workTypeCtrl,
                  decoration: InputDecoration(
                    labelText: l10n.castingsWorkTypeLabel,
                  ),
                ),
              ] else if (_step == 1) ...[
                DropdownButtonFormField<String>(
                  initialValue: _venueType,
                  decoration: InputDecoration(
                    labelText: l10n.castingsVenueTypeLabel,
                  ),
                  items: [
                    for (final vt in allowedCastingVenueTypes)
                      DropdownMenuItem(
                        value: vt,
                        child: Text(_venueLabel(l10n, vt)),
                      ),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _venueType = v);
                  },
                ),
                const SizedBox(height: BeautySpacing.space12),
                TextField(
                  controller: _venueNameCtrl,
                  decoration: InputDecoration(
                    labelText: l10n.castingsVenueNameLabel,
                  ),
                ),
                const SizedBox(height: BeautySpacing.space12),
                TextField(
                  controller: _venueAddrCtrl,
                  decoration: InputDecoration(
                    labelText: l10n.castingsVenueAddressLabel,
                  ),
                ),
                const SizedBox(height: BeautySpacing.space12),
                DropdownButtonFormField<String>(
                  initialValue: _branchId,
                  decoration: InputDecoration(
                    labelText: l10n.castingsBranchLabel,
                  ),
                  items: [
                    for (final b in lookups.branches)
                      DropdownMenuItem(value: b.id, child: Text(b.name)),
                  ],
                  onChanged: (v) => setState(() => _branchId = v),
                ),
                const SizedBox(height: BeautySpacing.space12),
                DropdownButtonFormField<String>(
                  initialValue: _areaId,
                  decoration: InputDecoration(
                    labelText: l10n.castingsAreaLabel,
                  ),
                  items: [
                    for (final a in lookups.areas)
                      DropdownMenuItem(value: a.id, child: Text(a.name)),
                  ],
                  onChanged: (v) => setState(() => _areaId = v),
                ),
                if (lookups.resources.isNotEmpty) ...[
                  const SizedBox(height: BeautySpacing.space12),
                  DropdownButtonFormField<String?>(
                    initialValue: _resourceId,
                    decoration: InputDecoration(labelText: l10n.resourcesTitle),
                    items: [
                      DropdownMenuItem<String?>(
                        value: null,
                        child: Text(l10n.portfolioNoCategory),
                      ),
                      for (final r in lookups.resources)
                        DropdownMenuItem<String?>(
                          value: r.id,
                          child: Text(r.name),
                        ),
                    ],
                    onChanged: (v) => setState(() => _resourceId = v),
                  ),
                ],
                const SizedBox(height: BeautySpacing.space12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.castingsStartsAtLabel),
                  subtitle: Text(
                    _startsAt.toLocal().toString().substring(0, 16),
                  ),
                  onTap: () => _pickDateTime(isStart: true),
                ),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(l10n.castingsEndsAtLabel),
                  subtitle: Text(_endsAt.toLocal().toString().substring(0, 16)),
                  onTap: () => _pickDateTime(isStart: false),
                ),
              ] else ...[
                TextField(
                  controller: _slotsCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: l10n.castingsSlotsLabel,
                  ),
                ),
                const SizedBox(height: BeautySpacing.space12),
                Wrap(
                  spacing: BeautySpacing.space8,
                  children: [
                    for (final c in const ['PAID', 'TFP', 'NEGOTIABLE'])
                      ChoiceChip(
                        label: Text(
                          c == 'PAID'
                              ? l10n.directoryCompPaid
                              : c == 'TFP'
                              ? l10n.directoryCompTfp
                              : l10n.directoryCompNegotiable,
                        ),
                        selected: _compType == c,
                        onSelected: (_) => setState(() => _compType = c),
                      ),
                  ],
                ),
                const SizedBox(height: BeautySpacing.space12),
                TextField(
                  controller: _compSummaryCtrl,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: l10n.castingsCompSummaryLabel,
                  ),
                ),
                const SizedBox(height: BeautySpacing.space12),
                DropdownButtonFormField<String>(
                  initialValue: _visibility,
                  decoration: InputDecoration(
                    labelText: l10n.castingsVisibilityLabel,
                  ),
                  items: [
                    DropdownMenuItem(
                      value: 'PUBLIC_PROFESSIONAL',
                      child: Text(l10n.castingsVisibilityPublic),
                    ),
                    DropdownMenuItem(
                      value: 'INVITE_ONLY',
                      child: Text(l10n.castingsVisibilityInviteOnly),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _visibility = v);
                  },
                ),
              ],
              const SizedBox(height: BeautySpacing.space24),
              Row(
                children: [
                  if (_step > 0)
                    Expanded(
                      child: AppButton(
                        label: l10n.designBack,
                        variant: AppButtonVariant.outline,
                        onPressed: () => setState(() => _step--),
                      ),
                    ),
                  if (_step > 0) const SizedBox(width: BeautySpacing.space8),
                  if (_step < 2)
                    Expanded(
                      child: AppButton(
                        label: l10n.brandOnboardingNext,
                        onPressed: () => setState(() => _step++),
                      ),
                    )
                  else ...[
                    Expanded(
                      child: AppButton(
                        label: l10n.castingsSaveDraftCta,
                        variant: AppButtonVariant.outline,
                        loading: _submitting,
                        onPressed: () => _submit(draftOnly: true),
                      ),
                    ),
                    const SizedBox(width: BeautySpacing.space8),
                    Expanded(
                      child: AppButton(
                        label: l10n.castingsPublishCta,
                        loading: _submitting,
                        onPressed: () => _submit(draftOnly: false),
                      ),
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
