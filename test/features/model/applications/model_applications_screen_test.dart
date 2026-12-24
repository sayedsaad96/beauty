import 'package:beauty/app/app.dart';
import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/collab_shared/terms_editor/domain/terms_models.dart';
import 'package:beauty/features/model/applications/data/model_applications_repository.dart';
import 'package:beauty/features/model/applications/presentation/model_applications_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeModelAppsRepo implements ModelApplicationsRepository {
  bool returnStale = true;

  @override
  Future<List<ModelApplicationItem>> fetchMyApplications() async => [
    ModelApplicationItem(
      id: 'app-1',
      castingId: 'c-1',
      origin: 'APPLIED',
      status: 'OFFERED',
      version: 1,
      agreementId: 'ag-1',
      agreementVersion: 2,
      activeVersionId: 'v-2',
      previousTerms: CollaborationTermsDraft(
        startsAt: DateTime.utc(2026, 12, 30, 10),
        endsAt: DateTime.utc(2026, 12, 30, 13),
        venueType: 'STUDIO',
        venueName: 'A',
        venueAddressText: 'Addr',
        compensationType: 'TFP',
      ),
      terms: CollaborationTermsDraft(
        startsAt: DateTime.utc(2026, 12, 30, 10),
        endsAt: DateTime.utc(2026, 12, 30, 13),
        venueType: 'STUDIO',
        venueName: 'A',
        venueAddressText: 'Addr',
        compensationType: 'PAID',
        amount: 1200,
      ),
    ),
  ];

  @override
  Future<Result<String, CommandError>> respond({
    required String applicationId,
    required int expectedVersion,
    required String action,
    required String intentId,
  }) async => const Result.success('WITHDRAWN');

  @override
  Future<Result<String, CommandError>> approveOffer({
    required String agreementId,
    required int expectedVersion,
    required String agreementVersionId,
    required String intentId,
  }) async {
    if (returnStale) {
      return const Result.failure(
        CommandError(
          code: 'TERMS_VERSION_CHANGED',
          messageKey: 'TERMS_CHANGED',
          retryable: false,
        ),
      );
    }
    return const Result.success('READY_TO_CONFIRM');
  }

  @override
  Future<Result<String, CommandError>> counterOffer({
    required String agreementId,
    required int expectedVersion,
    required CollaborationTermsDraft terms,
    required String intentId,
  }) async => const Result.success('COUNTER_PROPOSED');
}

void main() {
  testWidgets(
    'AT-25 stale-version approval displays terms changed banner and diff',
    (tester) async {
      final repo = _FakeModelAppsRepo();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            modelApplicationsRepositoryProvider.overrideWithValue(repo),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('ar'),
            localizationsDelegates: appLocalizationDelegates,
            supportedLocales: const [Locale('ar')],
            home: const Directionality(
              textDirection: TextDirection.rtl,
              child: ModelApplicationsScreen(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('OFFERED'), findsOneWidget);
      await tester.tap(find.text('قبول العرض'));
      await tester.pumpAndSettle();

      expect(
        find.text('تم تعديل البنود — راجعي الفروقات قبل الموافقة مجدداً.'),
        findsWidgets,
      );
      expect(find.textContaining('نوع المقابل: TFP ← PAID'), findsOneWidget);
    },
  );
}
