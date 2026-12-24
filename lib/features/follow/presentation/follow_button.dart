import 'package:beauty/core/flags/feature_flags.dart';
import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/follow/domain/follow_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Flag-gated Follow button (`follow_and_digest`, default OFF).
/// Renders nothing when the flag is disabled so P0 brand profile stays unchanged.
class FollowButton extends ConsumerWidget {
  const FollowButton({required this.brandId, super.key});

  final String brandId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    bool enabled;
    try {
      enabled = ref
          .watch(featureFlagsProvider)
          .value
          .isEnabled('follow_and_digest');
    } catch (_) {
      enabled = false;
    }
    if (!enabled || brandId.isEmpty) return const SizedBox.shrink();

    final isFollowing = ref.watch(followedBrandsProvider).contains(brandId);
    return Padding(
      padding: const EdgeInsets.only(top: BeautySpacing.space8),
      child: AppButton(
        label: isFollowing ? 'إلغاء المتابعة' : 'متابعة',
        variant: isFollowing
            ? AppButtonVariant.outline
            : AppButtonVariant.primary,
        onPressed: () =>
            ref.read(followedBrandsProvider.notifier).toggle(brandId),
      ),
    );
  }
}
