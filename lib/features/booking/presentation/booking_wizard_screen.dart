import 'dart:async';

import 'package:beauty/core/format/money.dart';
import 'package:beauty/core/links/attribution_token_store.dart';
import 'package:beauty/core/time/date_formatters.dart';
import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/form_fields.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/components/stepper_bars.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/booking/data/booking_draft_store.dart';
import 'package:beauty/features/booking/data/booking_repository.dart';
import 'package:beauty/features/booking/domain/booking_models.dart';
import 'package:beauty/features/booking/rebook/presentation/rebook_banner.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

class BookingWizardScreen extends ConsumerStatefulWidget {
  const BookingWizardScreen({
    required this.brandId,
    this.initialBranchId,
    this.initialServiceId,
    this.sourcePortfolioId,
    this.rebookSourceType,
    this.rebookSourceId,
    this.rebookBanner,
    this.attributionToken,
    this.resumeToken,
    this.onBack,
    this.onRequireSignIn,
    this.onBookingCreated,
    this.clock,
    super.key,
  });

  final String brandId;
  final String? initialBranchId;
  final String? initialServiceId;
  final String? sourcePortfolioId;
  final String? rebookSourceType;
  final String? rebookSourceId;
  final Widget? rebookBanner;
  final String? attributionToken;
  final String? resumeToken;
  final VoidCallback? onBack;
  final ValueChanged<String>? onRequireSignIn;
  final ValueChanged<BookingSubmitResult>? onBookingCreated;
  final DateTime Function()? clock;

  @override
  ConsumerState<BookingWizardScreen> createState() =>
      _BookingWizardScreenState();
}

class _BookingWizardScreenState extends ConsumerState<BookingWizardScreen> {
  final _uuid = const Uuid();
  final _addressCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();

  AsyncViewStatus _status = AsyncViewStatus.loading;
  BookingCatalogData? _catalog;
  int _step = 0;

  String? _branchId;
  final Map<String, int> _quantities = {};
  List<BookingSelectedItem>? _restoredItems;
  String _locationMode = 'IN_BRANCH';
  String? _clientAreaId;
  String _executionMode = 'PARALLEL';
  DateTime _date = DateTime.now().add(const Duration(days: 1));
  String? _sourcePortfolioId;
  String? _rebookSourceType;
  String? _rebookSourceId;
  String? _attributionToken;

  BookingPreviewResult? _preview;
  BookingPreviewSlot? _selectedSlot;
  bool _acceptedSequentialAlt = false;
  String? _draftIntentId;
  String? _inlineError;
  bool _priceChangedNeedsAccept = false;
  bool _loadingPreview = false;
  bool _submitting = false;
  BookingSubmitResult? _submitResult;

  DateTime get _now => (widget.clock ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    _sourcePortfolioId = widget.sourcePortfolioId;
    _rebookSourceType = widget.rebookSourceType;
    _rebookSourceId = widget.rebookSourceId;
    _attributionToken = widget.attributionToken;
    _load();
  }

  @override
  void dispose() {
    _addressCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  String _formatIsoDate(DateTime dt) =>
      '${dt.year.toString().padLeft(4, '0')}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';

  List<BookingSelectedItem> _selectedItems() {
    final restored = _restoredItems;
    if (restored != null) {
      return List<BookingSelectedItem>.unmodifiable(restored);
    }
    return buildSelectedBookingItems(
      quantities: _quantities,
      executionMode: _executionMode,
    );
  }

  void _handleBack() {
    unawaited(ref.read(bookingDraftStoreProvider).clear().catchError((_) {}));
    widget.onBack?.call();
  }

  String _branchTimezone(BookingCatalogData? catalog) {
    final previewTz = _preview?.branchTimezone;
    if (previewTz != null && previewTz.isNotEmpty) return previewTz;
    final branch = catalog?.branches
        .where((b) => b.id == _branchId)
        .firstOrNull;
    return branch?.timezone ?? 'Africa/Cairo';
  }

  Future<void> _load() async {
    setState(() {
      _status = AsyncViewStatus.loading;
      _inlineError = null;
    });
    try {
      final bookingRepo = ref.read(bookingRepositoryProvider);
      final catalog = await bookingRepo.fetchCatalog(widget.brandId);
      if (_attributionToken == null || _attributionToken!.isEmpty) {
        try {
          _attributionToken = await ref
              .read(attributionTokenStoreProvider)
              .readForBrand(widget.brandId, now: _now);
        } catch (_) {
          // Best-effort attribution lookup.
        }
      }
      BookingDraft? draft;
      if (widget.resumeToken != null && widget.resumeToken!.isNotEmpty) {
        try {
          draft = await ref
              .read(bookingDraftStoreProvider)
              .readForResume(
                resumeToken: widget.resumeToken,
                currentUserId: bookingRepo.currentUserId,
                now: _now,
              );
        } catch (_) {
          // Draft store failures must never block loading the booking wizard.
          draft = null;
        }
      }
      if (!mounted) return;

      _catalog = catalog;
      _branchId =
          widget.initialBranchId ??
          (catalog.branches.isNotEmpty ? catalog.branches.first.id : null);
      if (widget.initialServiceId != null) {
        _quantities[widget.initialServiceId!] = 1;
      }

      if (draft != null && draft.brandId == widget.brandId) {
        final l10n = AppLocalizations.of(context)!;
        if (draft.isExpired(_now)) {
          try {
            await ref.read(bookingDraftStoreProvider).clear();
          } catch (_) {
            // Best-effort draft cleanup on expiry.
          }
          _inlineError = l10n.bookingDraftExpired;
        } else {
          _draftIntentId = draft.intentId;
          _branchId = draft.branchId;
          _restoredItems = List<BookingSelectedItem>.of(draft.items);
          _quantities
            ..clear()
            ..addEntries(
              draft.items.map((e) => MapEntry(e.branchServiceId, e.quantity)),
            );
          _executionMode = draft.items.isNotEmpty
              ? draft.items.first.executionMode
              : 'PARALLEL';
          _locationMode = draft.locationMode;
          _clientAreaId = draft.clientAreaId;
          _addressCtrl.text = draft.addressText ?? '';
          _notesCtrl.text = draft.addressNotes ?? '';
          _date = DateTime.tryParse(draft.dateIso) ?? _date;
          _selectedSlot = draft.selectedSlot;
          _acceptedSequentialAlt = draft.selectedSlot.isSequentialAlternative;
          _sourcePortfolioId = draft.sourcePortfolioId;
          _rebookSourceType = draft.rebookSourceType;
          _rebookSourceId = draft.rebookSourceId;
          _attributionToken = draft.attributionToken;
          _step = 3;
          setState(() => _status = AsyncViewStatus.data);
          await _recheckRestoredDraft(draft);
          return;
        }
      }

      setState(() => _status = AsyncViewStatus.data);
    } catch (_) {
      if (!mounted) return;
      setState(() => _status = AsyncViewStatus.error);
    }
  }

  Future<void> _recheckRestoredDraft(BookingDraft draft) async {
    final l10n = AppLocalizations.of(context)!;
    final res = await ref
        .read(bookingRepositoryProvider)
        .preview(
          branchId: draft.branchId,
          dateIso: draft.dateIso,
          locationMode: draft.locationMode,
          clientAreaId: draft.clientAreaId,
          items: draft.items,
          attributionToken: _attributionToken,
          intentId: _uuid.v4(),
        );
    if (!mounted) return;
    if (!res.isSuccess) {
      setState(() => _inlineError = l10n.bookingOfflineBlocked);
      return;
    }
    final preview = res.value!;
    final matching = preview.slots
        .where(
          (s) =>
              s.startAtUtc == draft.selectedSlot.startAtUtc &&
              s.endAtUtc == draft.selectedSlot.endAtUtc &&
              s.planKind == draft.selectedSlot.planKind,
        )
        .firstOrNull;
    setState(() {
      _preview = preview;
      if (matching == null) {
        _selectedSlot = null;
        _acceptedSequentialAlt = false;
        _step = 2;
        _inlineError = l10n.bookingSlotTaken;
      } else {
        _selectedSlot = matching;
        _acceptedSequentialAlt = matching.isSequentialAlternative;
        if (preview.quote.total != draft.expectedTotal ||
            preview.quote.quoteHash != draft.quoteHash) {
          _priceChangedNeedsAccept = true;
          _inlineError = l10n.bookingPriceChanged;
        }
      }
    });
  }

  Future<void> _fetchPreview() async {
    final branchId = _branchId;
    final items = _selectedItems();
    if (branchId == null || items.isEmpty) return;
    setState(() {
      _loadingPreview = true;
      _inlineError = null;
      _selectedSlot = null;
      _acceptedSequentialAlt = false;
    });
    final res = await ref
        .read(bookingRepositoryProvider)
        .preview(
          branchId: branchId,
          dateIso: _formatIsoDate(_date),
          locationMode: _locationMode,
          clientAreaId: _locationMode == 'CLIENT_HOME' ? _clientAreaId : null,
          items: items,
          attributionToken: _attributionToken,
          intentId: _uuid.v4(),
        );
    if (!mounted) return;
    setState(() {
      _loadingPreview = false;
      if (!res.isSuccess) {
        _inlineError = res.error!.code;
        return;
      }
      _preview = res.value;
      _step = 2;
    });
  }

  Future<void> _submitOrGateGuest() async {
    if (_submitting || _submitResult != null) return;
    final repo = ref.read(bookingRepositoryProvider);
    final l10n = AppLocalizations.of(context)!;
    final branchId = _branchId;
    final slot = _selectedSlot;
    final preview = _preview;
    final items = _selectedItems();
    if (branchId == null || slot == null || preview == null || items.isEmpty) {
      return;
    }
    if (_locationMode == 'CLIENT_HOME' && _addressCtrl.text.trim().isEmpty) {
      setState(() => _inlineError = l10n.designRequired);
      return;
    }
    final intentId = _draftIntentId ??= _uuid.v4();

    if (!repo.isAuthenticated) {
      final resumeToken = _uuid.v4();
      final draft = BookingDraft(
        intentId: intentId,
        resumeToken: resumeToken,
        expiresAt: computeBookingDraftExpiry(
          now: _now,
          attributionTtlDays: _catalog?.attributionTtlDays ?? 7,
        ),
        brandId: widget.brandId,
        branchId: branchId,
        items: items,
        locationMode: _locationMode,
        clientAreaId: _locationMode == 'CLIENT_HOME' ? _clientAreaId : null,
        addressText: _addressCtrl.text.trim().isEmpty
            ? null
            : _addressCtrl.text.trim(),
        addressNotes: _notesCtrl.text.trim().isEmpty
            ? null
            : _notesCtrl.text.trim(),
        dateIso: _formatIsoDate(_date),
        selectedSlot: slot,
        quoteHash: preview.quote.quoteHash,
        expectedTotal: preview.quote.total,
        sourcePortfolioId: _sourcePortfolioId,
        rebookSourceType: _rebookSourceType,
        rebookSourceId: _rebookSourceId,
        attributionToken: _attributionToken,
      );
      try {
        await ref.read(bookingDraftStoreProvider).save(draft);
      } catch (_) {
        if (!mounted) return;
        setState(() => _inlineError = l10n.bookingDraftSaveFailedNotice);
      }
      if (!mounted) return;
      widget.onRequireSignIn?.call(
        '/book/${widget.brandId}?resumeToken=$resumeToken',
      );
      return;
    }

    setState(() {
      _submitting = true;
      _inlineError = null;
    });
    final res = await repo.submitBooking(
      branchId: branchId,
      items: items,
      locationMode: _locationMode,
      clientAreaId: _locationMode == 'CLIENT_HOME' ? _clientAreaId : null,
      startAtUtc: slot.startAtUtc,
      planKind: slot.planKind,
      quoteHash: preview.quote.quoteHash,
      addressText: _locationMode == 'CLIENT_HOME' ? _addressCtrl.text : null,
      addressNotes: _locationMode == 'CLIENT_HOME' ? _notesCtrl.text : null,
      attributionToken: _attributionToken,
      rebookSourceType: _rebookSourceType,
      rebookSourceId: _rebookSourceId,
      intentId: intentId,
    );
    if (!mounted) return;
    if (!res.isSuccess) {
      final err = res.error!;
      setState(() {
        _submitting = false;
        _inlineError = err.retryable ? l10n.bookingOfflineBlocked : err.code;
      });
      return;
    }
    // Show confirmed server result immediately; local cleanup must never hide success.
    setState(() {
      _submitting = false;
      _submitResult = res.value;
    });
    unawaited(
      ref.read(bookingDraftStoreProvider).clear().catchError((Object _) {}),
    );
    unawaited(
      ref
          .read(attributionTokenStoreProvider)
          .clearForBrand(widget.brandId)
          .catchError((Object _) {}),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = BeautyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;

    if (_submitResult != null) {
      final result = _submitResult!;
      return Scaffold(
        appBar: AppTopBar(title: l10n.bookingSuccessTitle),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(BeautySpacing.gutter),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l10n.bookingSuccessTitle, style: textTheme.headlineSmall),
                const SizedBox(height: BeautySpacing.space8),
                Text(l10n.bookingSuccessReference(result.bookingId)),
                const SizedBox(height: BeautySpacing.space4),
                Text(l10n.bookingSuccessStatus(result.bookingStatus)),
                const SizedBox(height: BeautySpacing.space12),
                Text(l10n.bookingPaymentOutsideApp),
                const SizedBox(height: BeautySpacing.space20),
                AppButton(
                  label: l10n.bookingViewDetailsCta,
                  onPressed: widget.onBookingCreated == null
                      ? null
                      : () => widget.onBookingCreated!(result),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppTopBar(
        title: l10n.bookingWizardTitle,
        backLabel: widget.onBack == null ? null : l10n.designBack,
        onBack: widget.onBack == null ? null : _handleBack,
      ),
      body: SafeArea(
        top: false,
        child: AsyncStateView<BookingCatalogData>(
          status: _status,
          data: _catalog,
          onRetry: _load,
          dataBuilder: (context, catalog) => ListView(
            padding: const EdgeInsets.all(BeautySpacing.gutter),
            children: [
              ?(widget.rebookBanner ??
                  (_rebookSourceType != null ? const RebookBanner() : null)),
              StepperBars(
                labels: [
                  l10n.brandProfileTabServices,
                  l10n.exploreLocationModeLabel,
                  l10n.bookingLoadSlotsCta,
                  l10n.bookingSubmitCta,
                ],
                currentStep: _step,
              ),
              const SizedBox(height: BeautySpacing.space12),
              if (_inlineError != null) ...[
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.warningContainer,
                    borderRadius: BeautyRadii.md,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(BeautySpacing.space12),
                    child: Text(
                      _inlineError!,
                      style: TextStyle(color: colors.warning),
                    ),
                  ),
                ),
                const SizedBox(height: BeautySpacing.space12),
              ],
              if (_step == 0) _buildStepServices(context, catalog),
              if (_step == 1) _buildStepLocationDate(context, catalog),
              if (_step == 2) _buildStepSlots(context),
              if (_step == 3) _buildStepReview(context, catalog),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStepServices(BuildContext context, BookingCatalogData catalog) {
    final l10n = AppLocalizations.of(context)!;
    final services = catalog.services
        .where((s) => s.branchId == _branchId)
        .toList(growable: false);
    final hasAny = _selectedItems().isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (catalog.branches.length > 1) ...[
          DropdownButtonFormField<String>(
            initialValue: _branchId,
            decoration: InputDecoration(labelText: l10n.teamBranchLabel),
            items: [
              for (final b in catalog.branches)
                DropdownMenuItem(value: b.id, child: Text(b.name)),
            ],
            onChanged: (v) {
              if (v == null) return;
              setState(() {
                _branchId = v;
                _quantities.clear();
                _restoredItems = null;
              });
            },
          ),
          const SizedBox(height: BeautySpacing.space12),
        ],
        for (final svc in services) ...[
          AppCard(
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(svc.name),
                      Text(
                        '${formatEgp((svc.priceAmount * 100).round())} · ${l10n.lookPreviewDurationMinutes(svc.durationMin)}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                AppIconButton(
                  semanticLabel: l10n.bookingDecreaseQty,
                  icon: const Icon(LucideIcons.minus),
                  onPressed: () {
                    final q = _quantities[svc.branchServiceId] ?? 0;
                    if (q > 0) {
                      setState(() {
                        _quantities[svc.branchServiceId] = q - 1;
                        _restoredItems = null;
                      });
                    }
                  },
                ),
                Text('${_quantities[svc.branchServiceId] ?? 0}'),
                AppIconButton(
                  semanticLabel: l10n.bookingIncreaseQty,
                  icon: const Icon(LucideIcons.plus),
                  onPressed: () {
                    final q = _quantities[svc.branchServiceId] ?? 0;
                    if (q < svc.maxQuantity) {
                      setState(() {
                        _quantities[svc.branchServiceId] = q + 1;
                        _restoredItems = null;
                      });
                    }
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: BeautySpacing.space8),
        ],
        const SizedBox(height: BeautySpacing.space12),
        AppButton(
          label: l10n.brandOnboardingNext,
          onPressed: hasAny ? () => setState(() => _step = 1) : null,
        ),
      ],
    );
  }

  Widget _buildStepLocationDate(
    BuildContext context,
    BookingCatalogData catalog,
  ) {
    final l10n = AppLocalizations.of(context)!;
    final branch = catalog.branches.where((b) => b.id == _branchId).firstOrNull;
    final supportsHome = branch?.acceptsHomeService == true;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: BeautySpacing.space8,
          children: [
            ChoiceChip(
              label: Text(l10n.exploreLocationInBranch),
              selected: _locationMode == 'IN_BRANCH',
              onSelected: (_) => setState(() => _locationMode = 'IN_BRANCH'),
            ),
            if (supportsHome)
              ChoiceChip(
                label: Text(l10n.exploreLocationHome),
                selected: _locationMode == 'CLIENT_HOME',
                onSelected: (_) =>
                    setState(() => _locationMode = 'CLIENT_HOME'),
              ),
          ],
        ),
        if (_locationMode == 'CLIENT_HOME' && branch != null) ...[
          const SizedBox(height: BeautySpacing.space12),
          DropdownButtonFormField<String?>(
            initialValue: _clientAreaId,
            decoration: InputDecoration(
              labelText: l10n.brandOnboardingAreaLabel,
            ),
            items: [
              for (final c in branch.coverageAreas)
                DropdownMenuItem<String?>(
                  value: c.areaId,
                  child: Text(
                    '${c.areaName} (${formatEgp((c.travelFeeAmount * 100).round())})',
                  ),
                ),
            ],
            onChanged: (v) => setState(() => _clientAreaId = v),
          ),
          const SizedBox(height: BeautySpacing.space12),
          AppTextField(
            label: l10n.bookingAddressLabel,
            controller: _addressCtrl,
          ),
          const SizedBox(height: BeautySpacing.space4),
          Text(
            l10n.bookingAddressPrivacyNote,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
        const SizedBox(height: BeautySpacing.space12),
        Wrap(
          spacing: BeautySpacing.space8,
          children: [
            ChoiceChip(
              label: Text(l10n.bookingModeParallel),
              selected: _executionMode == 'PARALLEL',
              onSelected: (_) => setState(() {
                _executionMode = 'PARALLEL';
                _restoredItems = null;
              }),
            ),
            ChoiceChip(
              label: Text(l10n.bookingModeSequential),
              selected: _executionMode == 'SEQUENTIAL',
              onSelected: (_) => setState(() {
                _executionMode = 'SEQUENTIAL';
                _restoredItems = null;
              }),
            ),
          ],
        ),
        const SizedBox(height: BeautySpacing.space12),
        OutlinedButton(
          onPressed: () async {
            final picked = await showDatePicker(
              context: context,
              initialDate: _date,
              firstDate: _now,
              lastDate: _now.add(const Duration(days: 120)),
            );
            if (picked != null && mounted) setState(() => _date = picked);
          },
          child: Text(_formatIsoDate(_date)),
        ),
        const SizedBox(height: BeautySpacing.space16),
        Row(
          children: [
            Expanded(
              child: AppButton(
                label: l10n.brandOnboardingPrevious,
                variant: AppButtonVariant.outline,
                onPressed: () => setState(() => _step = 0),
              ),
            ),
            const SizedBox(width: BeautySpacing.space8),
            Expanded(
              child: AppButton(
                label: l10n.bookingLoadSlotsCta,
                loading: _loadingPreview,
                onPressed: _fetchPreview,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildStepSlots(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final slots = _preview?.slots ?? const <BookingPreviewSlot>[];
    final timeZone = _branchTimezone(_catalog);
    final serviceNames = <String, String>{
      for (final svc in _catalog?.services ?? const <BookingServiceOption>[])
        svc.branchServiceId: svc.name,
    };
    final canContinue =
        _selectedSlot != null &&
        (!_selectedSlot!.isSequentialAlternative || _acceptedSequentialAlt);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (slots.isEmpty)
          EmptyState(message: l10n.bookingNoSlotsAvailable)
        else
          for (final slot in slots) ...[
            AppCard(
              onPressed: () => setState(() {
                _selectedSlot = slot;
                _acceptedSequentialAlt = false;
              }),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    formatBranchSlotRange(
                      startUtc: DateTime.parse(slot.startAtUtc).toUtc(),
                      endUtc: DateTime.parse(slot.endAtUtc).toUtc(),
                      timeZone: timeZone,
                    ),
                  ),
                  if (slot.items.isNotEmpty) ...[
                    const SizedBox(height: BeautySpacing.space4),
                    for (final item in slot.items)
                      Text(
                        '${serviceNames[item.branchServiceId] ?? ''} · '
                        '${formatBranchTime(DateTime.parse(item.startAt).toUtc(), timeZone: timeZone)} – '
                        '${formatBranchTime(DateTime.parse(item.endAt).toUtc(), timeZone: timeZone)}',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                  ],
                  if (slot.isSequentialAlternative)
                    Text(
                      l10n.bookingSequentialAltBadge,
                      style: TextStyle(color: BeautyTokens.of(context).warning),
                    ),
                ],
              ),
            ),
            const SizedBox(height: BeautySpacing.space8),
          ],
        if (_selectedSlot?.isSequentialAlternative == true) ...[
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: _acceptedSequentialAlt,
            title: Text(l10n.bookingAcceptSequentialAlt),
            onChanged: (v) =>
                setState(() => _acceptedSequentialAlt = v == true),
          ),
        ],
        const SizedBox(height: BeautySpacing.space12),
        Row(
          children: [
            Expanded(
              child: AppButton(
                label: l10n.brandOnboardingPrevious,
                variant: AppButtonVariant.outline,
                onPressed: () => setState(() => _step = 1),
              ),
            ),
            const SizedBox(width: BeautySpacing.space8),
            Expanded(
              child: AppButton(
                label: l10n.brandOnboardingNext,
                onPressed: canContinue ? () => setState(() => _step = 3) : null,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildStepReview(BuildContext context, BookingCatalogData catalog) {
    final l10n = AppLocalizations.of(context)!;
    final quote = _preview?.quote;
    if (quote == null) {
      return AppButton(
        label: l10n.bookingLoadSlotsCta,
        onPressed: _fetchPreview,
      );
    }

    final timeZone = _branchTimezone(catalog);
    final selectedSlot = _selectedSlot;

    final matchedDepositInstructions =
        quote.depositTotal > 0 && !quote.requiresApproval
        ? catalog.depositInstructionsForPolicy(quote.policyId)
        : null;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (selectedSlot != null) ...[
                Text(
                  formatBranchSlotRange(
                    startUtc: DateTime.parse(selectedSlot.startAtUtc).toUtc(),
                    endUtc: DateTime.parse(selectedSlot.endAtUtc).toUtc(),
                    timeZone: timeZone,
                  ),
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: BeautySpacing.space8),
              ],
              Text(
                '${l10n.bookingSubtotalLabel}: ${formatEgp((quote.subtotal * 100).round())}',
              ),
              Text(
                '${l10n.bookingTravelFeeLabel}: ${formatEgp((quote.travelFee * 100).round())}',
              ),
              Text(
                '${l10n.bookingTotalLabel}: ${formatEgp((quote.total * 100).round())}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Text(
                '${l10n.bookingDepositLabel}: ${formatEgp((quote.depositTotal * 100).round())}',
              ),
              const SizedBox(height: BeautySpacing.space8),
              Text(l10n.bookingPaymentOutsideApp),
              if (quote.requiresApproval) ...[
                const SizedBox(height: BeautySpacing.space4),
                Text(l10n.bookingApprovalNote),
              ],
            ],
          ),
        ),
        if (quote.depositTotal > 0 && quote.requiresApproval) ...[
          const SizedBox(height: BeautySpacing.space8),
          Text(l10n.bookingDepositInstructionsAfterApproval),
        ] else if (matchedDepositInstructions != null &&
            matchedDepositInstructions.isNotEmpty) ...[
          const SizedBox(height: BeautySpacing.space8),
          Text(matchedDepositInstructions),
        ],
        if (_locationMode == 'CLIENT_HOME') ...[
          const SizedBox(height: BeautySpacing.space12),
          AppTextField(
            label: l10n.bookingAddressLabel,
            controller: _addressCtrl,
          ),
          const SizedBox(height: BeautySpacing.space12),
          AppTextField(
            label: l10n.bookingNotesLabel,
            controller: _notesCtrl,
            maxLines: 2,
          ),
        ],
        if (_priceChangedNeedsAccept) ...[
          const SizedBox(height: BeautySpacing.space8),
          AppButton(
            label: l10n.bookingAcceptNewPriceCta,
            variant: AppButtonVariant.outline,
            onPressed: () => setState(() {
              _priceChangedNeedsAccept = false;
              _inlineError = null;
            }),
          ),
        ],
        const SizedBox(height: BeautySpacing.space16),
        Row(
          children: [
            Expanded(
              child: AppButton(
                label: l10n.brandOnboardingPrevious,
                variant: AppButtonVariant.outline,
                onPressed: () => setState(() => _step = 2),
              ),
            ),
            const SizedBox(width: BeautySpacing.space8),
            Expanded(
              child: AppButton(
                label: l10n.bookingSubmitCta,
                loading: _submitting,
                onPressed: _priceChangedNeedsAccept ? null : _submitOrGateGuest,
              ),
            ),
          ],
        ),
      ],
    );
  }
}
