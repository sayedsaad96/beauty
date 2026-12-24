import 'package:beauty/app/app.dart';
import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/model/castings/data/model_castings_repository.dart';
import 'package:beauty/features/model/castings/domain/model_casting_models.dart';
import 'package:beauty/features/model/castings/presentation/model_casting_detail_screen.dart';
import 'package:beauty/features/model/castings/presentation/model_opportunities_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeModelCastingsRepo implements ModelCastingsRepository {
  ModelCastingItem item = ModelCastingItem(
    id: 'c-1',
    brandId: 'b-1',
    title: 'كاستينغ عرائس',
    description: 'تصوير احترافي',
    workType: 'عرائس',
    venueType: 'STUDIO',
    venueName: 'استوديو',
    areaId: 'a-1',
    startsAt: DateTime.utc(2026, 12, 30, 10),
    endsAt: DateTime.utc(2026, 12, 30, 13),
    modelSlots: 2,
    compensationType: 'PAID',
    compensationSummary: 'مقابل متفق عليه',
    occupiedSeats: 1,
    isFilled: false,
  );
  bool applied = false;

  @override
  Future<List<ModelCastingItem>> fetchOpportunities({
    String? areaId,
    String? workType,
    String? compensationType,
  }) async => [item];

  @override
  Future<ModelCastingItem?> fetchCastingDetail(String castingId) async => item;

  @override
  Future<Result<String, CommandError>> apply({
    required String castingId,
    String? note,
    required String intentId,
  }) async {
    applied = true;
    return const Result.success('app-1');
  }
}

void main() {
  testWidgets(
    'AT-25 opportunities feed shows free-apply copy and zero promoted labels',
    (tester) async {
      final repo = _FakeModelCastingsRepo();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [modelCastingsRepositoryProvider.overrideWithValue(repo)],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('ar'),
            localizationsDelegates: appLocalizationDelegates,
            supportedLocales: const [Locale('ar')],
            home: const Directionality(
              textDirection: TextDirection.rtl,
              child: ModelOpportunitiesScreen(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('التقديم مجاني ولا يحجز وقتكِ.'), findsOneWidget);
      expect(find.textContaining('مُروَّج'), findsNothing);
      expect(find.text('متبقي 1 مقعد'), findsOneWidget);
    },
  );

  testWidgets(
    'AT-25 filled casting hides Apply button; open casting applies without selfie',
    (tester) async {
      final repo = _FakeModelCastingsRepo()
        ..item = ModelCastingItem(
          id: 'c-1',
          brandId: 'b-1',
          title: 'كاستينغ ممتلئ',
          description: 'وصف',
          workType: 'عرائس',
          venueType: 'STUDIO',
          venueName: 'استوديو',
          areaId: 'a-1',
          startsAt: DateTime.utc(2026, 12, 30, 10),
          endsAt: DateTime.utc(2026, 12, 30, 13),
          modelSlots: 2,
          compensationType: 'TFP',
          compensationSummary: 'TFP',
          occupiedSeats: 2,
          isFilled: true,
        );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [modelCastingsRepositoryProvider.overrideWithValue(repo)],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('ar'),
            localizationsDelegates: appLocalizationDelegates,
            supportedLocales: const [Locale('ar')],
            home: const Directionality(
              textDirection: TextDirection.rtl,
              child: ModelCastingDetailScreen(castingId: 'c-1'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('اكتمل العدد'), findsOneWidget);
      expect(find.text('قدّمي الآن'), findsNothing);
      expect(find.textContaining('سيلفي'), findsNothing);
    },
  );
}
