import 'package:beauty/app/app.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/business_dashboard/data/today_repository.dart';
import 'package:beauty/features/business_dashboard/domain/today_models.dart';
import 'package:beauty/features/business_dashboard/presentation/today_dashboard_screen.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeTodayRepo implements TodayDashboardRepository {
  _FakeTodayRepo(this.data);

  final TodayDashboardData data;

  @override
  Future<TodayDashboardData> fetchToday(
    String brandId, {
    String? branchId,
    DateTime? now,
  }) async => data;
}

Widget _wrap(TodayDashboardData data) => ProviderScope(
  overrides: [
    todayDashboardRepositoryProvider.overrideWithValue(_FakeTodayRepo(data)),
  ],
  child: MaterialApp(
    theme: AppTheme.light(),
    locale: const Locale('ar'),
    localizationsDelegates: appLocalizationDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: const TodayDashboardScreen(brandId: 'brand-1'),
  ),
);

void main() {
  testWidgets(
    'AT-21 AT-53 owner sees origin counts without GMV and expiring grant banner',
    (tester) async {
      await tester.pumpWidget(
        _wrap(
          TodayDashboardData(
            brandId: 'brand-1',
            branches: const [
              TodayBranchOption(id: 'br-1', name: 'الزمالك'),
              TodayBranchOption(id: 'br-2', name: 'المعادي'),
            ],
            todayBookingCount: 4,
            pendingActions: [
              TodayActionItem(
                bookingId: 'bk-1',
                branchId: 'br-1',
                code: 'B-201',
                bookingStatus: 'REQUESTED',
                kind: 'APPROVAL',
                scheduledStartAt: DateTime.utc(2026, 12, 24, 14),
              ),
            ],
            originCounts: const TodayOriginCounts(
              marketplace: 3,
              brandShareLink: 2,
              manualExternal: 5,
            ),
            hasExpiringGrant: true,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('كل الفروع'), findsOneWidget);
      expect(find.textContaining('المنحة الترويجية'), findsOneWidget);
      expect(find.text('3'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
      expect(find.text('5'), findsOneWidget);
      expect(find.textContaining('GMV'), findsNothing);
      expect(find.textContaining('إيرادات'), findsNothing);
    },
  );

  testWidgets(
    'AT-21 single-branch manager sees empty day cleanly without branch switcher',
    (tester) async {
      await tester.pumpWidget(
        _wrap(
          const TodayDashboardData(
            brandId: 'brand-1',
            branches: [TodayBranchOption(id: 'br-1', name: 'فرع واحد')],
            todayBookingCount: 0,
            pendingActions: [],
            originCounts: TodayOriginCounts(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('كل الفروع'), findsNothing);
      expect(find.text('لا توجد إجراءات مطلوبة اليوم.'), findsOneWidget);
    },
  );
}
