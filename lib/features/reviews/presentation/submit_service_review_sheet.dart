import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/app_toast.dart';
import 'package:beauty/design_system/components/form_fields.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/reviews/data/reviews_repository.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

class SubmitServiceReviewSheet extends ConsumerStatefulWidget {
  const SubmitServiceReviewSheet({
    required this.bookingId,
    this.onSubmitted,
    super.key,
  });

  final String bookingId;
  final VoidCallback? onSubmitted;

  @override
  ConsumerState<SubmitServiceReviewSheet> createState() =>
      _SubmitServiceReviewSheetState();
}

class _SubmitServiceReviewSheetState
    extends ConsumerState<SubmitServiceReviewSheet> {
  final _uuid = const Uuid();
  final _bodyCtrl = TextEditingController();
  int _rating = 5;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _bodyCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    final body = _bodyCtrl.text.trim();
    final l10n = AppLocalizations.of(context)!;
    if (body.length > 1000) {
      setState(() => _error = l10n.reviewMaxLengthError);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final res = await ref
        .read(reviewsRepositoryProvider)
        .submitServiceReview(
          bookingId: widget.bookingId,
          rating: _rating,
          body: body.isEmpty ? null : body,
          intentId: _uuid.v4(),
        );
    if (!mounted) return;
    setState(() => _busy = false);
    if (!res.isSuccess) {
      setState(() => _error = res.error!.code);
      return;
    }
    AppToast.show(
      context,
      l10n.reviewSubmittedToast,
      tone: AppToastTone.success,
    );
    widget.onSubmitted?.call();
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = BeautyTokens.of(context);
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          BeautySpacing.gutter,
          BeautySpacing.gutter,
          BeautySpacing.gutter,
          BeautySpacing.gutter + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.reviewSheetTitle,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: BeautySpacing.space12),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var star = 1; star <= 5; star++)
                    AppIconButton(
                      semanticLabel: '$star',
                      icon: Icon(
                        LucideIcons.star,
                        color: star <= _rating
                            ? colors.warning
                            : colors.onSurfaceVariant,
                      ),
                      onPressed: () => setState(() => _rating = star),
                    ),
                ],
              ),
              const SizedBox(height: BeautySpacing.space12),
              AppTextField(
                label: l10n.reviewBodyLabel,
                controller: _bodyCtrl,
                maxLines: 3,
              ),
              if (_error != null) ...[
                const SizedBox(height: BeautySpacing.space8),
                Text(_error!, style: TextStyle(color: colors.danger)),
              ],
              const SizedBox(height: BeautySpacing.space16),
              AppButton(
                label: l10n.reviewSubmitCta,
                loading: _busy,
                onPressed: _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
