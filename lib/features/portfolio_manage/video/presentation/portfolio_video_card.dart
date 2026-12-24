import 'package:beauty/core/flags/feature_flags.dart';
import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

/// Flag-gated short portfolio video preview shell (`PORTFOLIO_VIDEO`, default OFF).
/// Never autoplays on cellular networks and documents the FR-B14 cost/safety gate.
class PortfolioVideoCard extends ConsumerWidget {
  const PortfolioVideoCard({
    required this.title,
    required this.durationSeconds,
    this.onPlay,
    super.key,
  });

  final String title;
  final int durationSeconds;
  final VoidCallback? onPlay;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    bool enabled;
    try {
      enabled = ref
          .watch(featureFlagsProvider)
          .value
          .isEnabled('PORTFOLIO_VIDEO');
    } catch (_) {
      enabled = false;
    }

    final textTheme = Theme.of(context).textTheme;
    final colors = BeautyTokens.of(context);

    if (!enabled) {
      return AppCard(
        child: Row(
          children: [
            Icon(LucideIcons.videoOff, color: colors.onSurfaceVariant),
            const SizedBox(width: BeautySpacing.space12),
            Expanded(
              child: Text(
                'الفيديو القصير معطّل حاليًا بانتظار اعتماد التكلفة والسلامة (FR-B14).',
                style: textTheme.bodySmall,
              ),
            ),
          ],
        ),
      );
    }

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: colors.surfaceMuted,
              borderRadius: BeautyRadii.md,
            ),
            child: Padding(
              padding: const EdgeInsets.all(BeautySpacing.space16),
              child: Column(
                children: [
                  const Icon(LucideIcons.clapperboard),
                  const SizedBox(height: BeautySpacing.space8),
                  Text(title, style: textTheme.titleSmall),
                  Text('$durationSeconds ثانية', style: textTheme.labelSmall),
                ],
              ),
            ),
          ),
          const SizedBox(height: BeautySpacing.space8),
          Text(
            'لا يتم التشغيل التلقائي على بيانات الهاتف.',
            style: textTheme.bodySmall?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: BeautySpacing.space8),
          AppButton(
            label: 'تشغيل الفيديو',
            variant: AppButtonVariant.outline,
            onPressed: onPlay,
          ),
        ],
      ),
    );
  }
}
