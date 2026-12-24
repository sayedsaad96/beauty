import 'package:beauty/app/app.dart';
import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/collab_business/rebook/data/rebook_collab_repository.dart';
import 'package:beauty/features/collab_business/rebook/presentation/rebook_collab_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeRebookRepo implements RebookCollabRepository {
  var sent = false;

  @override
  Future<RebookCollabSeed> fetchSeed(String agreementId) async =>
      RebookCollabSeed(
        agreementId: agreementId,
        version: 3,
        defaultStartsAt: DateTime.utc(2026, 12, 30, 10),
        defaultEndsAt: DateTime.utc(2026, 12, 30, 13),
      );

  @override
  Future<Result<String, CommandError>> sendRebookInvite({
    required String agreementId,
    required int expectedVersion,
    required DateTime startsAt,
    required DateTime endsAt,
    required String intentId,
  }) async {
    sent = true;
    return const Result.success('new-casting-id');
  }
}

void main() {
  testWidgets('AT-52 shows no-carryover banner and sends rebook invite', (
    tester,
  ) async {
    final repo = _FakeRebookRepo();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [rebookCollabRepositoryProvider.overrideWithValue(repo)],
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('ar'),
          localizationsDelegates: appLocalizationDelegates,
          supportedLocales: const [Locale('ar')],
          home: const Directionality(
            textDirection: TextDirection.rtl,
            child: RebookCollabScreen(agreementId: 'ag-1'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.text('اتفاق جديد — موافقات وحقوق جديدة، لا يُرحَّل أي توقيع سابق.'),
      findsOneWidget,
    );
    expect(find.text('سيُطلب التحقق عند التأكيد إن لزم.'), findsOneWidget);
    await tester.tap(find.text('إرسال دعوة التعاون الجديد'));
    await tester.pumpAndSettle();
    expect(repo.sent, isTrue);
  });
}
