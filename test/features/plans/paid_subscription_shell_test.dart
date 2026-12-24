import 'package:beauty/app/app.dart';
import 'package:beauty/core/flags/feature_flags.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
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
}
