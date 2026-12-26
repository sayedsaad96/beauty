import 'package:beauty/core/flags/feature_flags.dart';
import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/app_toast.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/form_fields.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/crm/bulk_import/domain/crm_csv_validator.dart';
import 'package:beauty/features/crm/bulk_import/presentation/crm_bulk_import_sheet.dart';
import 'package:beauty/features/crm/data/crm_repository.dart';
import 'package:beauty/features/crm/domain/crm_models.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

class CrmScreen extends ConsumerStatefulWidget {
  const CrmScreen({
    required this.brandId,
    this.onBack,
    this.onBookForCustomer,
    super.key,
  });

  final String brandId;
  final VoidCallback? onBack;
  final void Function(String customerId, String displayName)? onBookForCustomer;

  @override
  ConsumerState<CrmScreen> createState() => _CrmScreenState();
}

class _CrmScreenState extends ConsumerState<CrmScreen> {
  final _uuid = const Uuid();
  final _searchCtrl = TextEditingController();
  AsyncViewStatus _status = AsyncViewStatus.loading;
  List<CrmCustomerItem> _customers = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _status = AsyncViewStatus.loading);
    try {
      final rows = await ref
          .read(crmRepositoryProvider)
          .fetchCustomers(widget.brandId, query: _searchCtrl.text);
      if (!mounted) return;
      setState(() {
        _customers = rows;
        _status = AsyncViewStatus.data;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _status = AsyncViewStatus.error);
    }
  }

  Future<void> _addCustomer() async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => const _AddCustomerDialog(),
    );
    if (name == null || name.trim().isEmpty || !mounted) return;
    await ref
        .read(crmRepositoryProvider)
        .upsertCustomer(
          brandId: widget.brandId,
          displayName: name,
          intentId: _uuid.v4(),
        );
    if (!mounted) return;
    await _load();
  }

  Future<void> _importCsvRows(List<CrmCsvRow> rows) async {
    if (rows.isEmpty) return;
    final res = await ref
        .read(crmRepositoryProvider)
        .importCsvBatch(
          brandId: widget.brandId,
          purposeNoticeAcked: true,
          rows: rows,
          intentId: _uuid.v4(),
        );
    if (!mounted) return;
    if (res.isSuccess) {
      AppToast.show(
        context,
        'تم استيراد ${rows.length} سجل عميلة.',
        tone: AppToastTone.success,
      );
      await _load();
    } else {
      AppToast.show(
        context,
        'تعذّر استيراد الملف (${res.error?.code ?? 'ERROR'}).',
        tone: AppToastTone.danger,
      );
    }
  }

  Future<void> _eraseCustomer(CrmCustomerItem c) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.crmEraseCta),
        content: Text(l10n.crmEraseConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.designCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.crmEraseCta),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await ref
        .read(crmRepositoryProvider)
        .eraseCustomer(
          brandId: widget.brandId,
          customerId: c.id,
          expectedVersion: c.version,
          intentId: _uuid.v4(),
        );
    if (!mounted) return;
    await _load();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = BeautyTokens.of(context);
    bool bulkImportEnabled;
    try {
      bulkImportEnabled = ref
          .watch(featureFlagsProvider)
          .value
          .isEnabled('crm_bulk_import');
    } catch (_) {
      bulkImportEnabled = false;
    }
    return Scaffold(
      appBar: AppTopBar(
        title: l10n.crmTitle,
        backLabel: widget.onBack == null ? null : l10n.designBack,
        onBack: widget.onBack,
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(BeautySpacing.gutter),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.surfaceMuted,
                      borderRadius: BeautyRadii.md,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(BeautySpacing.space12),
                      child: Text(
                        l10n.crmPurposeNotice,
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                  ),
                  const SizedBox(height: BeautySpacing.space12),
                  AppTextField(
                    label: l10n.crmSearchHint,
                    controller: _searchCtrl,
                    onChanged: (_) => _load(),
                  ),
                  const SizedBox(height: BeautySpacing.space8),
                  AppButton(
                    label: l10n.crmAddCustomerCta,
                    variant: AppButtonVariant.outline,
                    onPressed: _addCustomer,
                  ),
                  if (bulkImportEnabled) ...[
                    const SizedBox(height: BeautySpacing.space8),
                    AppButton(
                      label: 'استيراد CSV للعميلات',
                      variant: AppButtonVariant.ghost,
                      onPressed: () => CrmBulkImportSheet.show(
                        context,
                        onConfirmImport: (rows) {
                          _importCsvRows(rows);
                        },
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Expanded(
              child: AsyncStateView<List<CrmCustomerItem>>(
                status: _status,
                data: _customers,
                onRetry: _load,
                dataBuilder: (context, items) {
                  if (items.isEmpty) {
                    return Center(child: EmptyState(message: l10n.crmEmpty));
                  }
                  return ListView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: BeautySpacing.gutter,
                    ),
                    children: [
                      for (final c in items) ...[
                        AppCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Row(
                                children: [
                                  const Icon(LucideIcons.user),
                                  const SizedBox(width: BeautySpacing.space8),
                                  Expanded(
                                    child: Text(
                                      c.isErased
                                          ? l10n.crmErasedLabel
                                          : c.displayName,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium,
                                    ),
                                  ),
                                ],
                              ),
                              if (!c.isErased && c.phoneE164 != null)
                                Text(c.phoneE164!),
                              if (!c.isErased) ...[
                                const SizedBox(height: BeautySpacing.space8),
                                Wrap(
                                  spacing: BeautySpacing.space8,
                                  children: [
                                    if (widget.onBookForCustomer != null)
                                      AppButton(
                                        label: l10n.crmBookForCustomerCta,
                                        size: AppButtonSize.sm,
                                        variant: AppButtonVariant.outline,
                                        onPressed: () =>
                                            widget.onBookForCustomer!(
                                              c.id,
                                              c.displayName,
                                            ),
                                      ),
                                    AppButton(
                                      label: l10n.crmEraseCta,
                                      size: AppButtonSize.sm,
                                      variant: AppButtonVariant.ghost,
                                      onPressed: () => _eraseCustomer(c),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: BeautySpacing.space8),
                      ],
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _AddCustomerDialog extends StatefulWidget {
  const _AddCustomerDialog();

  @override
  State<_AddCustomerDialog> createState() => _AddCustomerDialogState();
}

class _AddCustomerDialogState extends State<_AddCustomerDialog> {
  final _nameCtrl = TextEditingController();

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(l10n.crmAddCustomerCta),
      content: AppTextField(
        label: l10n.manualBookingCustomerNameLabel,
        controller: _nameCtrl,
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.designCancel),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(_nameCtrl.text),
          child: Text(l10n.designSave),
        ),
      ],
    );
  }
}
