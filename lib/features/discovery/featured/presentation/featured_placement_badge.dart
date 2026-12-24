import 'package:beauty/core/flags/feature_flags.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Flag-gated Featured Placement label (`featured_placement`, default OFF · FR-M04, AT-47).
/// Clearly labels paid placements and states that safety/review ranking is never altered.
class FeaturedPlacementBadge extends ConsumerWidget {
  const FeaturedPlacementBadge({required this.isFeatured, super.key});

  final bool isFeatured;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (!isFeatured) return const SizedBox.shrink();
    bool enabled;
    try {
      enabled = ref
          .watch(featureFlagsProvider)
          .value
          .isEnabled('featured_placement');
    } catch (_) {
      enabled = false;
    }
    if (!enabled) return const SizedBox.shrink();

    final colors = BeautyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Semantics(
      label: 'مُروَّج / إعلان — لا يغيّر ترتيب السلامة أو التقييمات الموثّقة',
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surfaceMuted,
          borderRadius: BeautyRadii.sm,
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: BeautySpacing.space8,
            vertical: BeautySpacing.space4,
          ),
          child: Text('مُروَّج / إعلان', style: textTheme.labelSmall),
        ),
      ),
    );
  }
}
