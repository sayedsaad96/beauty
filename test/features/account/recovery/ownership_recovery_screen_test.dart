import 'package:beauty/app/app.dart';
import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/account/recovery/data/ownership_recovery_repository.dart';
import 'package:beauty/features/account/recovery/presentation/ownership_recovery_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeRecoveryRepo implements OwnershipRecoveryRepository {
  String? submittedSlug;

  @override
  Future<List<OwnershipRecoveryItem>> fetchMyRequests() async => [
    OwnershipRecoveryItem(
      id: 'req-1',
      brandId: 'b-1',
      status: 'PENDING_SECOND_REVIEW',
      createdAt: DateTime.utc(2026, 12, 24),
    ),
  ];

  @override
  Future<Result<String, CommandError>> submitRequest({
    required String brandSlug,
    required String ownershipRef,
    required String previousControlRef,
    String? additionalRef,
    required String intentId,
  }) async {
    submittedSlug = brandSlug;
    return const Result.success('SUBMITTED');
  }
}

void main() {
  testWidgets(
    'AT-42 submits brand ownership recovery with free-text references and shows status',
    (tester) async {
      final repo = _FakeRecoveryRepo();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            ownershipRecoveryRepositoryProvider.overrideWithValue(repo),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('ar'),
            localizationsDelegates: appLocalizationDelegates,
            supportedLocales: const [Locale('ar')],
            home: const Directionality(
              textDirection: TextDirection.rtl,
              child: OwnershipRecoveryScreen(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final fields = find.byType(TextField);
      await tester.enterText(fields.at(0), 'sara-beauty');
      await tester.enterText(fields.at(1), 'سجل انستجرام');
      await tester.enterText(fields.at(2), 'رابط قديم');
      await tester.tap(find.text('إرسال طلب الاسترداد'));
      await tester.pumpAndSettle();
      expect(repo.submittedSlug, 'sara-beauty');

      await tester.scrollUntilVisible(
        find.text('PENDING_SECOND_REVIEW'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('PENDING_SECOND_REVIEW'), findsOneWidget);
    },
  );
}
