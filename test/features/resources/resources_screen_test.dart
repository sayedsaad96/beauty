import 'package:beauty/app/app.dart';
import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/resources/data/resources_repository.dart';
import 'package:beauty/features/resources/domain/resource_models.dart';
import 'package:beauty/features/resources/presentation/resources_screen.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeResourcesRepo implements ResourcesRepository {
  @override
  Future<ResourcesOverview> fetchResources(String brandId) async =>
      ResourcesOverview(
        brandId: brandId,
        branches: const {'br-1': 'فرع المعادي'},
        resources: const [
          ResourceItem(
            id: 'res-1',
            branchId: 'br-1',
            name: 'كرسي 1',
            resourceType: 'CHAIR',
            capacityUnits: 2,
            isActive: true,
          ),
        ],
        timeBlocks: [
          TimeBlockItem(
            id: 'tb-1',
            branchId: 'br-1',
            startAt: DateTime.utc(2026, 12, 30, 10),
            endAt: DateTime.utc(2026, 12, 30, 14),
            reasonCode: 'CLOSED',
            note: 'صيانة',
          ),
        ],
      );

  @override
  Future<Result<String, CommandError>> upsertResource({
    required String brandId,
    required String branchId,
    String? resourceId,
    required String name,
    required String resourceType,
    required int capacityUnits,
    required bool isActive,
    required String intentId,
  }) async => const Result.failure(
    CommandError(
      code: 'RESOURCE_CONFLICT',
      messageKey: 'RESOURCE_CONFLICT',
      retryable: false,
      nextAction: '{"conflicts":["booking-101","booking-102"]}',
    ),
  );

  @override
  Future<Result<String, CommandError>> upsertTimeBlock({
    required String brandId,
    required String branchId,
    String? resourceId,
    required DateTime startAt,
    required DateTime endAt,
    required String reasonCode,
    String? note,
    required String intentId,
  }) async => const Result.failure(
    CommandError(
      code: 'RESOURCE_CONFLICT',
      messageKey: 'RESOURCE_CONFLICT',
      retryable: false,
      nextAction: '{"conflicts":["booking-205"]}',
    ),
  );

  @override
  Future<Result<int, CommandError>> removeTimeBlock({
    required String brandId,
    required String branchId,
    required String timeBlockId,
    required String intentId,
  }) async => const Result.success(2);
}

void main() {
  testWidgets(
    'AT-11 displays explicit capacity conflicts without auto-resolving',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            resourcesRepositoryProvider.overrideWithValue(_FakeResourcesRepo()),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('ar'),
            localizationsDelegates: appLocalizationDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const ResourcesScreen(brandId: 'brand-1'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.textContaining('لا تُستخدم هذه الشاشة لإدارة ورديات'),
        findsOneWidget,
      );
      await tester.tap(find.text('السعة (وحدات)'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).at(1), '1');
      await tester.tap(find.text('حفظ'));
      await tester.pumpAndSettle();

      expect(find.textContaining('لا تُلغى تلقائياً'), findsOneWidget);
      expect(find.textContaining('booking-101'), findsOneWidget);
    },
  );

  testWidgets('displays conflicts returned when adding a time block', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          resourcesRepositoryProvider.overrideWithValue(_FakeResourcesRepo()),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('ar'),
          localizationsDelegates: appLocalizationDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const ResourcesScreen(brandId: 'brand-1'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final addBlockBtn = find.text('إضافة فترة حظر');
    await tester.ensureVisible(addBlockBtn);
    await tester.tap(addBlockBtn);
    await tester.pumpAndSettle();
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();

    expect(find.textContaining('لا تُلغى تلقائياً'), findsOneWidget);
    expect(find.textContaining('booking-205'), findsOneWidget);
  });
}
