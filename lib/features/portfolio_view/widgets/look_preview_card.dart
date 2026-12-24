import 'package:beauty/core/format/money.dart';
import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Shared look preview card reused across brand portfolio preview (M2-18)
/// and client look detail (M4-03).
///
/// Enforces FR-D08 / FR-D10: only a linked AND currently bookable item shows
/// the booking CTA ("احجزي موعدك"). Unlinked or inactive items always show
/// the neutral "عرض الخدمات" CTA and never show "احجزي".
class LookPreviewCard extends StatelessWidget {
  const LookPreviewCard({
    required this.title,
    this.caption,
    this.categoryName,
    required this.isLinked,
    required this.bookableNow,
    this.priceAmount,
    this.durationMinutes,
    this.onBook,
    this.onViewServices,
    this.imageWidget,
    super.key,
  });

  final String title;
  final String? caption;
  final String? categoryName;
  final bool isLinked;
  final bool bookableNow;
  final num? priceAmount;
  final int? durationMinutes;
  final VoidCallback? onBook;
  final VoidCallback? onViewServices;
  final Widget? imageWidget;

  bool get canBook => isLinked && bookableNow;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = BeautyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (imageWidget != null) ...[
            ClipRRect(borderRadius: BeautyRadii.md, child: imageWidget),
            const SizedBox(height: BeautySpacing.space12),
          ],
          if (categoryName != null && categoryName!.trim().isNotEmpty) ...[
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.surfaceAccent,
                  borderRadius: BeautyRadii.pill,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: BeautySpacing.space8,
                    vertical: BeautySpacing.space4,
                  ),
                  child: Text(categoryName!, style: textTheme.labelSmall),
                ),
              ),
            ),
            const SizedBox(height: BeautySpacing.space8),
          ],
          Text(title, style: textTheme.titleMedium),
          if (caption != null && caption!.trim().isNotEmpty) ...[
            const SizedBox(height: BeautySpacing.space4),
            Text(
              caption!,
              style: textTheme.bodySmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ],
          if (canBook && (priceAmount != null || durationMinutes != null)) ...[
            const SizedBox(height: BeautySpacing.space12),
            Wrap(
              spacing: BeautySpacing.space8,
              runSpacing: BeautySpacing.space4,
              children: [
                if (priceAmount != null)
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.surfaceMuted,
                      borderRadius: BeautyRadii.pill,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: BeautySpacing.space12,
                        vertical: BeautySpacing.space4,
                      ),
                      child: Text(
                        formatEgp((priceAmount! * 100).round()),
                        style: textTheme.labelMedium,
                      ),
                    ),
                  ),
                if (durationMinutes != null)
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.surfaceMuted,
                      borderRadius: BeautyRadii.pill,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: BeautySpacing.space12,
                        vertical: BeautySpacing.space4,
                      ),
                      child: Text(
                        l10n.lookPreviewDurationMinutes(durationMinutes!),
                        style: textTheme.labelMedium,
                      ),
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: BeautySpacing.space12),
          if (canBook)
            AppButton(label: l10n.lookPreviewBookCta, onPressed: onBook)
          else
            AppButton(
              label: l10n.lookPreviewViewServicesCta,
              variant: AppButtonVariant.outline,
              onPressed: onViewServices,
            ),
        ],
      ),
    );
  }
}
