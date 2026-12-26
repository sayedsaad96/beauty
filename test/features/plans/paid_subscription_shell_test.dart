import 'package:beauty/app/app.dart';
import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/flags/feature_flags.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/plans/subscriptions_p1/data/subscription_p1_repository.dart';
import 'package:beauty/features/plans/subscriptions_p1/domain/subscription_p1_models.dart';
import 'package:beauty/features/plans/subscriptions_p1/presentation/paid_subscription_shell_screen.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _wrap({required bool enabled, required SubscriptionShellSnapshot snap}) {
  final cache =
      FeatureFlagsCache(
          load: () async => PublicSettings(
            flags: {'PAID_SUBSCRIPTIONS': enabled},
            config: const {},
          ),
        )
        ..value = PublicSettings(
          flags: {'PAID_SUBSCRIPTIONS': enabled},
          config: const {},
        );
  return ProviderScope(
    overrides: [
      featureFlagsProvider.overrideWith((ref) => cache),
      subscriptionShellProvider.overrideWithValue(snap),
    ],
    child: MaterialApp(
      theme: AppTheme.light(),
      locale: const Locale('ar'),
      localizationsDelegates: appLocalizationDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const PaidSubscriptionShellScreen(),
    ),
  );
}

void main() {
  test(
    'AT-45 entitlement precedence ranks paidVerified > promoGrant > free',
    () {
      expect(
        resolveEntitlementPrecedence(
          hasPaidVerified: true,
          hasActivePromoGrant: true,
        ),
        EntitlementTierSource.paidVerified,
      );
      expect(
        resolveEntitlementPrecedence(
          hasPaidVerified: false,
          hasActivePromoGrant: true,
        ),
        EntitlementTierSource.promoGrant,
      );
      expect(
        resolveEntitlementPrecedence(
          hasPaidVerified: false,
          hasActivePromoGrant: false,
        ),
        EntitlementTierSource.free,
      );
    },
  );

  testWidgets(
    'AT-45 AT-46 shows OD-13 disabled state and zero purchase UI when OFF',
    (tester) async {
      await tester.pumpWidget(
        _wrap(
          enabled: false,
          snap: const SubscriptionShellSnapshot(
            lifecycleState: SubscriptionLifecycleState.none,
            hasPaidVerified: false,
            hasActivePromoGrant: false,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.textContaining('OD-13'), findsOneWidget);
      expect(find.textContaining('ج.م'), findsNothing);
    },
  );

  testWidgets('AT-46 shows lifecycle statuses with zero final prices when ON', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(
        enabled: true,
        snap: const SubscriptionShellSnapshot(
          lifecycleState: SubscriptionLifecycleState.restorePending,
          hasPaidVerified: false,
          hasActivePromoGrant: true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('تُحدَّد الأسعار وقناة الدفع بعد اعتماد OD-13.'),
      findsOneWidget,
    );
    expect(find.text('جاري استعادة الاشتراك'), findsOneWidget);
    expect(find.textContaining('ج.م'), findsNothing);
  });

  test('AT-45 maps entitlement source and subscription state accurately', () {
    final active = mapSubscriptionSnapshot(
      entitlementSource: 'PAID_VERIFIED',
      subscriptionState: 'PAID_ACTIVE',
    );
    expect(active.lifecycleState, SubscriptionLifecycleState.active);
    expect(active.effectiveSource, EntitlementTierSource.paidVerified);

    final promo = mapSubscriptionSnapshot(
      entitlementSource: 'PROMO_GRANT',
      subscriptionState: 'FREE',
    );
    expect(promo.lifecycleState, SubscriptionLifecycleState.none);
    expect(promo.effectiveSource, EntitlementTierSource.promoGrant);

    final cancelled = mapSubscriptionSnapshot(
      entitlementSource: 'FREE',
      subscriptionState: 'PAID_CANCEL_SCHEDULED',
    );
    expect(cancelled.lifecycleState, SubscriptionLifecycleState.cancelled);
    expect(cancelled.effectiveSource, EntitlementTierSource.free);
  });

  testWidgets(
    'AT-46 loads live entitlement snapshot for brandId with zero prices',
    (tester) async {
      final repo = _FakeSubscriptionRepo();
      final cache =
          FeatureFlagsCache(
              load: () async => const PublicSettings(
                flags: {'PAID_SUBSCRIPTIONS': true},
                config: {},
              ),
            )
            ..value = const PublicSettings(
              flags: {'PAID_SUBSCRIPTIONS': true},
              config: {},
            );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            featureFlagsProvider.overrideWith((ref) => cache),
            subscriptionP1RepositoryProvider.overrideWithValue(repo),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('ar'),
            localizationsDelegates: appLocalizationDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const PaidSubscriptionShellScreen(brandId: 'brand-42'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(repo.lastBrandId, 'brand-42');
      expect(find.textContaining('promoGrant'), findsOneWidget);
      expect(find.text('تحديث حالة الاشتراك'), findsOneWidget);
      expect(find.textContaining('ج.م'), findsNothing);
    },
  );
}

class _FakeSubscriptionRepo implements SubscriptionP1Repository {
  String? lastBrandId;

  @override
  Future<SubscriptionShellSnapshot> fetchEntitlementSnapshot(
    String brandId,
  ) async {
    lastBrandId = brandId;
    return const SubscriptionShellSnapshot(
      lifecycleState: SubscriptionLifecycleState.none,
      hasPaidVerified: false,
      hasActivePromoGrant: true,
    );
  }

  @override
  Future<Result<String, CommandError>> verifyReceipt({
    required String brandId,
    required String storeTxRef,
    required String billingChannel,
    required String planCode,
    required String receiptState,
    required double netAmountEgp,
    required double taxAmountEgp,
    DateTime? verifiedUntil,
    required String intentId,
  }) async => const Result.success('ACTIVE');
}
