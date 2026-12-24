import 'package:beauty/core/flags/feature_flags.dart';
import 'package:beauty/core/format/money.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/loyalty/domain/loyalty_offer.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Flag-gated Loyalty / repeat-booking offers screen (`loyalty_offers`, default OFF).
class LoyaltyOffersScreen extends ConsumerWidget {
  const LoyaltyOffersScreen({this.onBack, super.key});

  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref
        .watch(featureFlagsProvider)
        .value
        .isEnabled('loyalty_offers');
    final colors = BeautyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;

    if (!enabled) {
      return Scaffold(
        appBar: AppTopBar(title: 'عروض الولاء', onBack: onBack),
        body: const SafeArea(
          top: false,
          child: EmptyState(message: 'ميزة عروض الولاء غير مفعّلة حاليًا.'),
        ),
      );
    }

    final offers = ref
        .watch(loyaltyOffersProvider)
        .where((o) => o.isEligibleForDisplay)
        .toList(growable: false);

    return Scaffold(
      appBar: AppTopBar(title: 'عروض الولاء', onBack: onBack),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.all(BeautySpacing.gutter),
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: colors.surfaceMuted,
                borderRadius: BeautyRadii.md,
              ),
              child: Padding(
                padding: const EdgeInsets.all(BeautySpacing.space12),
                child: Text(
                  'تُمنح عروض الولاء لإعادة الحجز فقط ولا تُمنح أبدًا مقابل كتابة تقييمات.',
                  style: textTheme.bodySmall,
                ),
              ),
            ),
            const SizedBox(height: BeautySpacing.space16),
            if (offers.isEmpty)
              const EmptyState(message: 'لا توجد عروض ولاء متاحة حاليًا.')
            else
              for (final offer in offers) ...[
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(offer.title, style: textTheme.titleMedium),
                      const SizedBox(height: BeautySpacing.space4),
                      Text(offer.description, style: textTheme.bodyMedium),
                      const SizedBox(height: BeautySpacing.space8),
                      Text(
                        offer.fundingSource == LoyaltyFundingSource.brand
                            ? 'مموّل من البراند'
                            : 'مموّل من المنصة',
                        style: textTheme.labelMedium,
                      ),
                      Text(
                        'الأهلية: ${offer.eligibilityNote}',
                        style: textTheme.bodySmall,
                      ),
                      Text(
                        'الميزانية المتبقية: ${formatEgp(offer.remainingBudgetEgp.round())}',
                        style: textTheme.bodySmall,
                      ),
                      Text(
                        'صالح حتى: ${offer.validUntil.toUtc().toIso8601String().split('T').first}',
                        style: textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: BeautySpacing.space12),
              ],
          ],
        ),
      ),
    );
  }
}
