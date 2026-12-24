import 'package:beauty/core/flags/feature_flags.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Promoted casting visibility rule (FR-M05, AT-48):
/// requires flag ON, trusted brand, reviewed casting, and promoted status.
bool canDisplayPromotedCasting({
  required bool flagEnabled,
  required bool brandTrusted,
  required bool castingReviewed,
  required bool isPromoted,
}) => flagEnabled && brandTrusted && castingReviewed && isPromoted;

class PromotedCastingBadge extends ConsumerWidget {
  const PromotedCastingBadge({
    required this.brandTrusted,
    required this.castingReviewed,
    required this.isPromoted,
    super.key,
  });

  final bool brandTrusted;
  final bool castingReviewed;
  final bool isPromoted;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    bool flagEnabled;
    try {
      flagEnabled = ref
          .watch(featureFlagsProvider)
          .value
          .isEnabled('promoted_casting');
    } catch (_) {
      flagEnabled = false;
    }

    if (!canDisplayPromotedCasting(
      flagEnabled: flagEnabled,
      brandTrusted: brandTrusted,
      castingReviewed: castingReviewed,
      isPromoted: isPromoted,
    )) {
      return const SizedBox.shrink();
    }

    final colors = BeautyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceMuted,
        borderRadius: BeautyRadii.sm,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: BeautySpacing.space8,
          vertical: BeautySpacing.space4,
        ),
        child: Text(
          'مُروَّج · الترويج لا يضمن إتمام التعاون أو القبول.',
          style: textTheme.labelSmall,
        ),
      ),
    );
  }
}
