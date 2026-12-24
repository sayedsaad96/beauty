import 'package:beauty/app/app.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/model/collaborations/data/model_collaborations_repository.dart';
import 'package:beauty/features/model/collaborations/presentation/model_collaborations_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeModelCollabsRepo implements ModelCollaborationsRepository {
  @override
  Future<ModelCollabsOverview> fetchOverview() async =>
      const ModelCollabsOverview(
        eligibilityState: 'PENDING_REVIEW',
        agreements: [
          ModelCollabSummary(
            agreementId: 'ag-own',
            sessionId: 's-1',
            status: 'AWAITING_VERIFICATION',
            version: 1,
          ),
        ],
        busySlots: [
          ModelBusySlotItem(
            id: 'slot-1',
            agreementId: 'ag-own',
            periodText: '2026-12-30 10:00 - 13:00',
            status: 'ACTIVE',
          ),
        ],
      );
}

void main() {
  testWidgets(
    'AT-26 model collabs shows isolation banner, eligibility notice, and verify CTA',
    (tester) async {
      var verifyTapped = false;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            modelCollaborationsRepositoryProvider.overrideWithValue(
              _FakeModelCollabsRepo(),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('ar'),
            localizationsDelegates: appLocalizationDelegates,
            supportedLocales: const [Locale('ar')],
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: ModelCollaborationsScreen(
                onStartVerification: () => verifyTapped = true,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('تظهر لكِ هنا بنودكِ وأجركِ ووقتكِ الخاص فقط.'),
        findsOneWidget,
      );
      expect(
        find.text(
          'أهليتكِ قيد المراجعة بانتظار اعتماد السياسة القانونية. لا يمكن تأكيد اتفاقات جديدة الآن.',
        ),
        findsOneWidget,
      );
      expect(find.textContaining('الهوية موثقة'), findsNothing);
      expect(find.textContaining('العمر موثق'), findsNothing);

      await tester.tap(find.text('بدء توثيق الصورة'));
      await tester.pumpAndSettle();
      expect(verifyTapped, isTrue);
    },
  );
}
