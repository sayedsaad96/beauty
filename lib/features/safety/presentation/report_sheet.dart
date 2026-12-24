import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/app_toast.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/safety/data/safety_repository.dart';
import 'package:beauty/features/safety/domain/safety_models.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

class ReportSheet extends ConsumerStatefulWidget {
  const ReportSheet({
    required this.targetType,
    required this.targetId,
    this.initialReasonCode,
    super.key,
  });

  final String targetType;
  final String targetId;
  final String? initialReasonCode;

  static Future<bool?> show(
    BuildContext context, {
    required String targetType,
    required String targetId,
    String? initialReasonCode,
  }) => showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    builder: (_) => ReportSheet(
      targetType: targetType,
      targetId: targetId,
      initialReasonCode: initialReasonCode,
    ),
  );

  @override
  ConsumerState<ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends ConsumerState<ReportSheet> {
  final _uuid = const Uuid();
  final _noteCtrl = TextEditingController();
  late final List<String> _reasons = safetyReasonsForTarget(widget.targetType);
  late String _reasonCode =
      widget.initialReasonCode != null &&
          _reasons.contains(widget.initialReasonCode)
      ? widget.initialReasonCode!
      : _reasons.first;
  bool _submitting = false;

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    setState(() => _submitting = true);
    final res = await ref
        .read(safetyRepositoryProvider)
        .submitReport(
          targetType: widget.targetType,
          targetId: widget.targetId,
          reasonCode: _reasonCode,
          note: _noteCtrl.text,
          intentId: _uuid.v4(),
        );
    if (!mounted) return;
    setState(() => _submitting = false);
    final l10n = AppLocalizations.of(context)!;
    if (res.isSuccess) {
      AppToast.show(
        context,
        l10n.safetyReportSentToast,
        tone: AppToastTone.success,
      );
      Navigator.of(context).pop(true);
    } else {
      AppToast.show(context, res.error!.messageKey, tone: AppToastTone.danger);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          BeautySpacing.gutter,
          BeautySpacing.space16,
          BeautySpacing.gutter,
          MediaQuery.of(context).viewInsets.bottom + BeautySpacing.space24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.safetyReportTitle,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: BeautySpacing.space12),
            DropdownButtonFormField<String>(
              initialValue: _reasonCode,
              decoration: InputDecoration(
                labelText: l10n.safetyReportReasonLabel,
              ),
              items: [
                for (final r in _reasons)
                  DropdownMenuItem(
                    value: r,
                    child: Text(safetyReasonLabelsAr[r] ?? r),
                  ),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _reasonCode = v);
              },
            ),
            const SizedBox(height: BeautySpacing.space12),
            TextField(
              controller: _noteCtrl,
              maxLength: 500,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: l10n.safetyReportNoteLabel,
              ),
            ),
            const SizedBox(height: BeautySpacing.space12),
            AppButton(
              label: l10n.safetyReportSubmitCta,
              loading: _submitting,
              onPressed: _submit,
            ),
          ],
        ),
      ),
    );
  }
}
