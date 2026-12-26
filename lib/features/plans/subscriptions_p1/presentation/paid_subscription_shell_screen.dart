import 'package:beauty/core/flags/feature_flags.dart';
import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/plans/subscriptions_p1/data/subscription_p1_repository.dart';
import 'package:beauty/features/plans/subscriptions_p1/domain/subscription_p1_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Flag-gated paid digital subscriptions UI shell (`PAID_SUBSCRIPTIONS`, default OFF · OD-13).
/// Exposes zero final prices, zero purchase buttons, and zero simulated receipts.
class PaidSubscriptionShellScreen extends ConsumerWidget {
  const PaidSubscriptionShellScreen({
    this.brandId = '',
    this.onBack,
    super.key,
  });

  final String brandId;
  final VoidCallback? onBack;

  String _lifecycleLabel(SubscriptionLifecycleState s) => switch (s) {
    SubscriptionLifecycleState.none => 'لا يوجد اشتراك مدفوع',
    SubscriptionLifecycleState.active => 'اشتراك نشط (مُتحقَّق من الخادم)',
    SubscriptionLifecycleState.restorePending => 'جاري استعادة الاشتراك',
    SubscriptionLifecycleState.cancelled => 'ملغي (ينتهي بنهاية الفترة)',
    SubscriptionLifecycleState.refunded => 'مسترد',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    bool enabled;
    try {
      enabled = ref
          .watch(featureFlagsProvider)
          .value
          .isEnabled('PAID_SUBSCRIPTIONS');
    } catch (_) {
      enabled = false;
    }

    if (!enabled) {
      return Scaffold(
        appBar: AppTopBar(title: 'الاشتراكات الرقمية', onBack: onBack),
        body: const SafeArea(
          top: false,
          child: EmptyState(
            message: 'الاشتراكات المدفوعة معطّلة افتراضيًا بانتظار اعتماد القرار (OD-13). لا توجد أي عملية شراء حاليًا.',
          ),
        ),
      );
    }

    final providedSnapshot = ref.watch(subscriptionShellProvider);
    final isDefaultSnapshot =
        providedSnapshot.lifecycleState == SubscriptionLifecycleState.none &&
        !providedSnapshot.hasPaidVerified &&
        !providedSnapshot.hasActivePromoGrant;
    final liveSnapshot = (brandId.isNotEmpty && isDefaultSnapshot)
        ? ref.watch(subscriptionShellAsyncProvider(brandId))
        : null;
    final snapshot = liveSnapshot?.value ?? providedSnapshot;
    final colors = BeautyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppTopBar(title: 'الاشتراكات الرقمية', onBack: onBack),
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
                  'تُحدَّد الأسعار وقناة الدفع بعد اعتماد OD-13.',
                  style: textTheme.bodySmall,
                ),
              ),
            ),
            const SizedBox(height: BeautySpacing.space16),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('الحالة الحالية', style: textTheme.titleMedium),
                  const SizedBox(height: BeautySpacing.space8),
                  Text(
                    _lifecycleLabel(snapshot.lifecycleState),
                    style: textTheme.bodyMedium,
                  ),
                  const SizedBox(height: BeautySpacing.space4),
                  Text(
                    'مصدر الاستحقاق الفعّال: ${snapshot.effectiveSource.name}',
                    style: textTheme.bodySmall,
                  ),
                  if (brandId.isNotEmpty) ...[
                    const SizedBox(height: BeautySpacing.space8),
                    AppButton(
                      label: 'تحديث حالة الاشتراك',
                      variant: AppButtonVariant.outline,
                      size: AppButtonSize.sm,
                      onPressed: () => ref.invalidate(
                        subscriptionShellAsyncProvider(brandId),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: BeautySpacing.space12),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('حالات الدورة (هيكل P1)', style: textTheme.titleSmall),
                  const SizedBox(height: BeautySpacing.space8),
                  Text(
                    '• الاستعادة: بانتظار ربط قناة الفوترة المعتمدة',
                    style: textTheme.bodySmall,
                  ),
                  Text(
                    '• الإلغاء: يحتفظ بالمزايا حتى نهاية المدة',
                    style: textTheme.bodySmall,
                  ),
                  Text(
                    '• الاسترداد: يُحدَّث بعد تحقق الخادم من الإيصال',
                    style: textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
