import 'package:beauty/core/flags/feature_flags.dart';
import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/crm/bulk_import/domain/crm_csv_validator.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Flag-gated CRM bulk CSV import sheet (`crm_bulk_import`, default OFF · FR-C06).
class CrmBulkImportSheet extends ConsumerStatefulWidget {
  const CrmBulkImportSheet({this.onConfirmImport, super.key});

  final ValueChanged<List<CrmCsvRow>>? onConfirmImport;

  static Future<void> show(
    BuildContext context, {
    ValueChanged<List<CrmCsvRow>>? onConfirmImport,
  }) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    builder: (_) => CrmBulkImportSheet(onConfirmImport: onConfirmImport),
  );

  @override
  ConsumerState<CrmBulkImportSheet> createState() => _CrmBulkImportSheetState();
}

class _CrmBulkImportSheetState extends ConsumerState<CrmBulkImportSheet> {
  final _csvCtrl = TextEditingController();
  bool _purposeAcknowledged = false;
  CrmCsvValidationResult? _preview;

  @override
  void dispose() {
    _csvCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final enabled = ref
        .watch(featureFlagsProvider)
        .value
        .isEnabled('crm_bulk_import');
    if (!enabled) {
      return const SafeArea(
        child: Padding(
          padding: EdgeInsets.all(BeautySpacing.gutter),
          child: Text('ميزة الاستيراد الجماعي غير مفعّلة حاليًا.'),
        ),
      );
    }

    final textTheme = Theme.of(context).textTheme;
    final canImport =
        _purposeAcknowledged && (_preview?.validRows.isNotEmpty ?? false);

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(BeautySpacing.gutter),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const AppTopBar(title: 'استيراد CSV للعميلات'),
            const SizedBox(height: BeautySpacing.space8),
            Text(
              'الصيغة المطلوبة: display_name,phone (أرقام مصرية +20 فقط). لا يُرسل أي تسويق تلقائيًا.',
              style: textTheme.bodySmall,
            ),
            const SizedBox(height: BeautySpacing.space12),
            TextField(
              controller: _csvCtrl,
              maxLines: 5,
              decoration: const InputDecoration(
                labelText: 'محتوى ملف CSV',
                hintText: 'سارة أحمد,+201001234567',
              ),
            ),
            const SizedBox(height: BeautySpacing.space8),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _purposeAcknowledged,
              title: const Text(
                'أقرّ بوجود غرض مشروع وموافقة العميلات لتسجيل بياناتهن ضمن سجل المتابعة.',
              ),
              onChanged: (v) =>
                  setState(() => _purposeAcknowledged = v ?? false),
            ),
            const SizedBox(height: BeautySpacing.space8),
            AppButton(
              label: 'معاينة وفحص البيانات',
              variant: AppButtonVariant.outline,
              onPressed: () =>
                  setState(() => _preview = validateCrmCsv(_csvCtrl.text)),
            ),
            if (_preview != null) ...[
              const SizedBox(height: BeautySpacing.space12),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'صفوف صالحة: ${_preview!.validRows.length} · أخطاء: ${_preview!.errors.length}',
                      style: textTheme.titleSmall,
                    ),
                    for (final err in _preview!.errors)
                      Text(
                        'سطر ${err.line}: ${err.reason}',
                        style: textTheme.bodySmall,
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: BeautySpacing.space12),
            AppButton(
              label: 'تأكيد الاستيراد',
              onPressed: canImport
                  ? () {
                      widget.onConfirmImport?.call(_preview!.validRows);
                      Navigator.of(context).pop();
                    }
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}
