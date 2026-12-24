import 'package:beauty/app/app.dart';
import 'package:beauty/core/flags/feature_flags.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/loyalty/domain/loyalty_offer.dart';
import 'package:beauty/features/loyalty/presentation/loyalty_offers_screen.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _wrap({required bool enabled, required List<LoyaltyOffer> offers}) {
  final cache =
      FeatureFlagsCache(
          load: () async => PublicSettings(
            flags: {'loyalty_offers': enabled},
            config: const {},
          ),
        )
        ..value = PublicSettings(
          flags: {'loyalty_offers': enabled},
          config: const {},
        );
  return ProviderScope(
    overrides: [
      featureFlagsProvider.overrideWith((ref) => cache),
      loyaltyOffersProvider.overrideWithValue(offers),
    ],
    child: MaterialApp(
      theme: AppTheme.light(),
      locale: const Locale('ar'),
      localizationsDelegates: appLocalizationDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const LoyaltyOffersScreen(),
    ),
  );
}

void main() {
  final offers = [
    LoyaltyOffer(
      id: 'ok',
      title: 'خصم إعادة الحجز',
      description: 'للعميلات العائدات خلال 60 يومًا.',
      fundingSource: LoyaltyFundingSource.brand,
      remainingBudgetEgp: 2500,
      validUntil: DateTime.utc(2027, 2, 1),
      eligibilityNote: 'حجز سابق مكتمل',
    ),
    LoyaltyOffer(
      id: 'blocked-review',
      title: 'مكافأة تقييم',
      description: 'غير مسموح.',
      fundingSource: LoyaltyFundingSource.platform,
      remainingBudgetEgp: 500,
      validUntil: DateTime.utc(2027, 2, 1),
      eligibilityNote: 'تقييم',
      isReviewReward: true,
    ),
    LoyaltyOffer(
      id: 'exhausted',
      title: 'عرض منتهي الميزانية',
      description: 'نفدت الميزانية.',
      fundingSource: LoyaltyFundingSource.brand,
      remainingBudgetEgp: 0,
      validUntil: DateTime.utc(2027, 2, 1),
      eligibilityNote: 'حجز سابق',
    ),
  ];

  testWidgets('AT-56 shows disabled state when loyalty_offers flag is OFF', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(enabled: false, offers: offers));
    await tester.pumpAndSettle();
    expect(find.text('ميزة عروض الولاء غير مفعّلة حاليًا.'), findsOneWidget);
    expect(find.text('خصم إعادة الحجز'), findsNothing);
  });

  testWidgets('AT-56 renders eligible offers only and forbids review rewards', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(enabled: true, offers: offers));
    await tester.pumpAndSettle();

    expect(
      find.text(
        'تُمنح عروض الولاء لإعادة الحجز فقط ولا تُمنح أبدًا مقابل كتابة تقييمات.',
      ),
      findsOneWidget,
    );
    expect(find.text('خصم إعادة الحجز'), findsOneWidget);
    expect(find.text('مموّل من البراند'), findsOneWidget);
    expect(find.text('مكافأة تقييم'), findsNothing);
    expect(find.text('عرض منتهي الميزانية'), findsNothing);
  });
}
