import 'package:beauty/core/flags/feature_flags.dart';
import 'package:beauty/core/format/money.dart';
import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/app_toast.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/loyalty/data/loyalty_repository.dart';
import 'package:beauty/features/loyalty/domain/loyalty_offer.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

/// Flag-gated Loyalty / repeat-booking offers screen (`loyalty_offers`, default OFF).
class LoyaltyOffersScreen extends ConsumerWidget {
  const LoyaltyOffersScreen({
    this.bookingId,
    this.onRedeemOffer,
    this.onBack,
    super.key,
  });

  final String? bookingId;
  final ValueChanged<LoyaltyOffer>? onRedeemOffer;
  final VoidCallback? onBack;

  Future<void> _redeem(
    BuildContext context,
    WidgetRef ref,
    LoyaltyOffer offer,
  ) async {
    if (onRedeemOffer != null) {
      onRedeemOffer!(offer);
      return;
    }
    final targetBookingId = bookingId?.trim() ?? '';
    if (targetBookingId.isEmpty) return;
    final repo = ref.read(loyaltyRepositoryProvider);
    if (repo == null) {
      AppToast.show(
        context,
        'خدمة استرداد العرض غير متاحة حاليًا.',
        tone: AppToastTone.danger,
      );
      return;
    }
    final res = await repo.redeemOffer(
      offerId: offer.id,
      bookingId: targetBookingId,
      intentId: const Uuid().v4(),
    );
    if (!context.mounted) return;
    if (res.isSuccess) {
      AppToast.show(
        context,
        'تم تطبيق عرض الولاء بنجاح.',
        tone: AppToastTone.success,
      );
      ref.invalidate(loyaltyOffersAsyncProvider);
    } else {
      AppToast.show(
        context,
        'تعذّر استرداد العرض (${res.error?.code ?? 'ERROR'}).',
        tone: AppToastTone.danger,
      );
    }
  }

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

    final directOffers = ref.watch(loyaltyOffersProvider);
    final rawOffers = directOffers.isNotEmpty
        ? directOffers
        : (ref.watch(loyaltyOffersAsyncProvider).value ?? const []);
    final offers = rawOffers
        .where((o) => o.isEligibleForDisplay)
        .toList(growable: false);
    final canRedeem =
        onRedeemOffer != null || (bookingId?.trim().isNotEmpty ?? false);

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
                      if (canRedeem) ...[
                        const SizedBox(height: BeautySpacing.space8),
                        AppButton(
                          label: 'استخدام العرض',
                          variant: AppButtonVariant.outline,
                          size: AppButtonSize.sm,
                          onPressed: () => _redeem(context, ref, offer),
                        ),
                      ],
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
