import 'package:beauty/app/app.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/insights/data/insights_repository.dart';
import 'package:beauty/features/insights/domain/insights_models.dart';
import 'package:beauty/features/insights/presentation/business_insights_screen.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeInsightsRepo implements InsightsRepository {
  _FakeInsightsRepo(this.data);

  final BrandInsightsData data;

  @override
  Future<BrandInsightsData> fetchInsights(
    String brandId, {
    bool extended90Days = false,
  }) async => data;
}

void main() {
  testWidgets(
    'AT-21 Free brand sees 30d basic only, external label, and no revenue claims',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            insightsRepositoryProvider.overrideWithValue(
              _FakeInsightsRepo(
                const BrandInsightsData(
                  brandId: 'b-1',
                  days: 30,
                  hasExtendedAccess: false,
                  marketplaceCount: 4,
                  brandLinkCount: 2,
                  manualExternalCount: 6,
                  confirmed: 10,
                  completed: 8,
                  cancelled: 1,
                  noShow: 0,
                  pendingRequests: 2,
                  returningPct: 35,
                  occupancyPct: 60,
                ),
              ),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('ar'),
            localizationsDelegates: appLocalizationDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const BusinessInsightsScreen(brandId: 'b-1'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('90 يوماً'), findsNothing);
      expect(find.textContaining('خارج المنصة'), findsOneWidget);
      expect(find.textContaining('لا تضمن أرباح'), findsOneWidget);
      expect(find.textContaining('إيرادات'), findsNothing);
    },
  );
}
