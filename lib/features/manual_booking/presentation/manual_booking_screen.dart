import 'package:beauty/core/format/phone.dart';
import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/form_fields.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/manual_booking/data/manual_booking_repository.dart';
import 'package:beauty/features/manual_booking/domain/manual_booking_models.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

class ManualBookingScreen extends ConsumerStatefulWidget {
  const ManualBookingScreen({
    required this.brandId,
    this.initialCustomerId,
    this.initialCustomerName,
    this.onBack,
    this.onCreated,
    super.key,
  });

  final String brandId;
  final String? initialCustomerId;
  final String? initialCustomerName;
  final VoidCallback? onBack;
  final ValueChanged<ManualBookingCreated>? onCreated;

  @override
  ConsumerState<ManualBookingScreen> createState() =>
      _ManualBookingScreenState();
}

class _ManualBookingScreenState extends ConsumerState<ManualBookingScreen> {
  final _uuid = const Uuid();
  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();

  AsyncViewStatus _status = AsyncViewStatus.loading;
  ManualBookingSetupData? _setup;
  String? _branchId;
  String? _serviceId;
  String? _customerId;
  String _channel = 'WHATSAPP';
  String _dateIso = '';
  List<String> _slots = const [];
  String? _selectedSlot;
  String? _quoteHash;
  bool _depositVerified = false;
  bool _busy = false;
  String? _error;
  ManualBookingCreated? _created;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now().add(const Duration(days: 1));
    _dateIso =
        '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    _customerId = widget.initialCustomerId;
    if (widget.initialCustomerName != null) {
      _nameCtrl.text = widget.initialCustomerName!;
    }
    _load();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _status = AsyncViewStatus.loading);
    try {
      final setup = await ref
          .read(manualBookingRepositoryProvider)
          .fetchSetup(widget.brandId);
      if (!mounted) return;
      final branchId = setup.branches.isNotEmpty
          ? setup.branches.first.id
          : null;
      final svc = setup.services
          .where((s) => s.branchId == branchId)
          .firstOrNull;
      setState(() {
        _setup = setup;
        _branchId = branchId;
        _serviceId = svc?.branchServiceId;
        _status = AsyncViewStatus.data;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _status = AsyncViewStatus.error);
    }
  }

  Future<void> _preview() async {
    if (_branchId == null || _serviceId == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final res = await ref
        .read(manualBookingRepositoryProvider)
        .previewSlot(
          branchId: _branchId!,
          branchServiceId: _serviceId!,
          quantity: 1,
          dateIso: _dateIso,
          intentId: _uuid.v4(),
        );
    if (!mounted) return;
    setState(() {
      _busy = false;
      if (!res.isSuccess) {
        _error = res.error!.code;
        return;
      }
      _slots = res.value!.slotStarts;
      _quoteHash = res.value!.quoteHash;
      _selectedSlot = _slots.isNotEmpty ? _slots.first : null;
    });
  }

  Future<void> _submit() async {
    final setup = _setup;
    if (setup == null ||
        _branchId == null ||
        _serviceId == null ||
        _selectedSlot == null ||
        _quoteHash == null) {
      return;
    }
    final l10n = AppLocalizations.of(context)!;
    String? phoneE164;
    if (_customerId == null && _phoneCtrl.text.trim().isNotEmpty) {
      try {
        phoneE164 = normalizeEgyptianMobile(_phoneCtrl.text.trim());
      } on FormatException {
        setState(() => _error = l10n.brandOnboardingRequiredField);
        return;
      }
    }
    if (_customerId == null && _nameCtrl.text.trim().isEmpty) {
      setState(() => _error = l10n.brandOnboardingRequiredField);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final res = await ref
        .read(manualBookingRepositoryProvider)
        .createManualBooking(
          branchId: _branchId!,
          branchServiceId: _serviceId!,
          quantity: 1,
          startAtUtc: _selectedSlot!,
          quoteHash: _quoteHash!,
          externalChannel: _channel,
          customerId: _customerId,
          displayName: _customerId == null ? _nameCtrl.text : null,
          phoneE164: phoneE164,
          depositVerified: setup.canVerifyDeposit ? _depositVerified : false,
          intentId: _uuid.v4(),
        );
    if (!mounted) return;
    setState(() => _busy = false);
    if (!res.isSuccess) {
      setState(() => _error = res.error!.code);
      return;
    }
    setState(() => _created = res.value);
    widget.onCreated?.call(res.value!);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = BeautyTokens.of(context);

    if (_created != null) {
      return Scaffold(
        appBar: AppTopBar(
          title: l10n.manualBookingTitle,
          backLabel: widget.onBack == null ? null : l10n.designBack,
          onBack: widget.onBack,
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(BeautySpacing.gutter),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  l10n.manualBookingCreatedTitle,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: BeautySpacing.space12),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.surfaceMuted,
                    borderRadius: BeautyRadii.md,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(BeautySpacing.space12),
                    child: Text(l10n.manualBookingNoCommissionNotice),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Scaffold(
      appBar: AppTopBar(
        title: l10n.manualBookingTitle,
        backLabel: widget.onBack == null ? null : l10n.designBack,
        onBack: widget.onBack,
      ),
      body: SafeArea(
        top: false,
        child: AsyncStateView<ManualBookingSetupData>(
          status: _status,
          data: _setup,
          onRetry: _load,
          dataBuilder: (context, setup) {
            final branchServices = setup.services
                .where((s) => s.branchId == _branchId)
                .toList();
            return ListView(
              padding: const EdgeInsets.all(BeautySpacing.gutter),
              children: [
                if (_error != null) ...[
                  DecoratedBox(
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
                  const SizedBox(height: BeautySpacing.space12),
                ],
                AppTextField(
                  label: l10n.manualBookingCustomerNameLabel,
                  controller: _nameCtrl,
                ),
                const SizedBox(height: BeautySpacing.space12),
                AppTextField(
                  label: l10n.manualBookingPhoneOptionalLabel,
                  controller: _phoneCtrl,
                  keyboardType: TextInputType.phone,
                ),
                const SizedBox(height: BeautySpacing.space12),
                if (branchServices.isNotEmpty)
                  DropdownButtonFormField<String>(
                    initialValue: _serviceId,
                    decoration: InputDecoration(
                      labelText: l10n.brandOnboardingServiceNameLabel,
                    ),
                    items: [
                      for (final s in branchServices)
                        DropdownMenuItem(
                          value: s.branchServiceId,
                          child: Text(s.name),
                        ),
                    ],
                    onChanged: (v) => setState(() => _serviceId = v),
                  ),
                const SizedBox(height: BeautySpacing.space12),
                DropdownButtonFormField<String>(
                  initialValue: _channel,
                  decoration: InputDecoration(
                    labelText: l10n.manualBookingChannelLabel,
                  ),
                  items: [
                    for (final c in manualExternalChannels)
                      DropdownMenuItem(value: c, child: Text(c)),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _channel = v);
                  },
                ),
                const SizedBox(height: BeautySpacing.space12),
                AppButton(
                  label: l10n.bookingLoadSlotsCta,
                  variant: AppButtonVariant.outline,
                  loading: _busy,
                  onPressed: _preview,
                ),
                if (_slots.isNotEmpty) ...[
                  const SizedBox(height: BeautySpacing.space12),
                  DropdownButtonFormField<String>(
                    initialValue: _selectedSlot,
                    items: [
                      for (final slot in _slots)
                        DropdownMenuItem(value: slot, child: Text(slot)),
                    ],
                    onChanged: (v) => setState(() => _selectedSlot = v),
                  ),
                ],
                if (setup.canVerifyDeposit) ...[
                  const SizedBox(height: BeautySpacing.space8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _depositVerified,
                    title: Text(l10n.manualBookingDepositVerifiedLabel),
                    onChanged: (v) => setState(() => _depositVerified = v),
                  ),
                ] else ...[
                  const SizedBox(height: BeautySpacing.space8),
                  Text(
                    l10n.manualBookingDepositPermissionNote,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: colors.onSurfaceVariant),
                  ),
                ],
                const SizedBox(height: BeautySpacing.space16),
                AppButton(
                  label: l10n.manualBookingSubmitCta,
                  loading: _busy,
                  onPressed: _selectedSlot == null ? null : _submit,
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
