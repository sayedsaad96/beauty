import 'package:beauty/app/app.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/booking/home_visit_safety/data/home_visit_repository.dart';
import 'package:beauty/features/booking/home_visit_safety/presentation/home_visit_safety_card.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeHomeVisitRepo implements HomeVisitRepository {
  _FakeHomeVisitRepo(this.card);

  final HomeVisitCardData? card;

  @override
  Future<HomeVisitCardData?> fetchCard(String bookingId) async => card;
}

void main() {
  testWidgets('AT-33 hides home address before CONFIRMED on business card', (
    tester,
  ) async {
    String? shared;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          homeVisitRepositoryProvider.overrideWithValue(
            _FakeHomeVisitRepo(
              const HomeVisitCardData(
                bookingId: 'b-1',
                bookingStatus: 'REQUESTED',
                areaId: 'المعادي',
                addressText: '12 شارع سري',
              ),
            ),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('ar'),
          localizationsDelegates: appLocalizationDelegates,
          supportedLocales: const [Locale('ar')],
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: HomeVisitSafetyCard(
                bookingId: 'b-1',
                isBusiness: true,
                areaLabel: 'المعادي',
                timeWindowLabel: '14:00 - 16:00',
                onShareText: (t) async => shared = t,
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('12 شارع سري'), findsNothing);
    expect(
      find.text(
        'لا يظهر العنوان التفصيلي قبل تأكيد الحجز. يظهر نطاق المنطقة فقط لحماية الخصوصية.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('مشاركة تفاصيل الزيارة مع شخص موثوق'));
    await tester.pumpAndSettle();
    expect(shared, contains('المعادي'));
    expect(shared, isNot(contains('12 شارع سري')));
  });

  testWidgets('AT-33 reveals home address when CONFIRMED on business card', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          homeVisitRepositoryProvider.overrideWithValue(
            _FakeHomeVisitRepo(
              const HomeVisitCardData(
                bookingId: 'b-1',
                bookingStatus: 'CONFIRMED',
                areaId: 'المعادي',
                addressText: '12 شارع دجلة',
              ),
            ),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('ar'),
          localizationsDelegates: appLocalizationDelegates,
          supportedLocales: const [Locale('ar')],
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: HomeVisitSafetyCard(bookingId: 'b-1', isBusiness: true),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('12 شارع دجلة'), findsOneWidget);
  });
}
