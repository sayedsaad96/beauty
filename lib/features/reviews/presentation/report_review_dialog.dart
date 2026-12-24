import 'package:beauty/design_system/components/app_toast.dart';
import 'package:beauty/design_system/components/form_fields.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/reviews/data/reviews_repository.dart';
import 'package:beauty/features/reviews/domain/review_models.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

class ReportReviewDialog extends ConsumerStatefulWidget {
  const ReportReviewDialog({required this.reviewId, super.key});

  final String reviewId;

  @override
  ConsumerState<ReportReviewDialog> createState() => _ReportReviewDialogState();
}

class _ReportReviewDialogState extends ConsumerState<ReportReviewDialog> {
  final _uuid = const Uuid();
  final _noteCtrl = TextEditingController();
  String _reason = serviceReviewReportReasons.first;
  bool _busy = false;

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    setState(() => _busy = true);
    final l10n = AppLocalizations.of(context)!;
    final res = await ref
        .read(reviewsRepositoryProvider)
        .reportReview(
          reviewId: widget.reviewId,
          reasonCode: _reason,
          note: _noteCtrl.text,
          intentId: _uuid.v4(),
        );
    if (!mounted) return;
    setState(() => _busy = false);
    if (res.isSuccess) {
      AppToast.show(
        context,
        l10n.reviewReportedToast,
        tone: AppToastTone.success,
      );
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(l10n.reviewReportTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              initialValue: _reason,
              items: [
                for (final r in serviceReviewReportReasons)
                  DropdownMenuItem(value: r, child: Text(r)),
              ],
              onChanged: (v) {
                if (v != null) setState(() => _reason = v);
              },
            ),
            const SizedBox(height: BeautySpacing.space12),
            AppTextField(
              label: l10n.reviewReportNoteLabel,
              controller: _noteCtrl,
              maxLines: 2,
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.designCancel),
        ),
        TextButton(
          onPressed: _busy ? null : _submit,
          child: Text(l10n.reviewReportSubmitCta),
        ),
      ],
    );
  }
}
