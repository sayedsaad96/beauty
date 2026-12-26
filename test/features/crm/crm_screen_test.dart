import 'package:beauty/app/app.dart';
import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/flags/feature_flags.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/crm/bulk_import/domain/crm_csv_validator.dart';
import 'package:beauty/features/crm/data/crm_repository.dart';
import 'package:beauty/features/crm/domain/crm_models.dart';
import 'package:beauty/features/crm/presentation/crm_screen.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeCrmRepo implements CrmRepository {
  String? erasedId;
  int fetchCalls = 0;
  List<CrmCsvRow> importedRows = const [];
  bool? importedNoticeAcked;
  String? linkedRequestId;

  @override
  Future<List<Map<String, dynamic>>> fetchAccountLinkRequests(
    String brandId,
  ) async => const [];

  @override
  Future<List<CrmCustomerItem>> fetchCustomers(
    String brandId, {
    String? query,
  }) async {
    fetchCalls += 1;
    return [
      const CrmCustomerItem(
        id: 'c-1',
        brandId: 'b-1',
        displayName: 'أميرة علي',
        phoneE164: '+201012345678',
        version: 1,
      ),
      CrmCustomerItem(
        id: 'c-2',
        brandId: 'b-1',
        displayName: 'محذوفة',
        version: 2,
        erasedAt: DateTime.utc(2026, 12, 20),
      ),
    ];
  }

  @override
  Future<CrmCustomerDetailData?> fetchCustomerDetail(
    String brandId,
    String customerId,
  ) async => null;

  @override
  Future<Result<String, CommandError>> upsertCustomer({
    required String brandId,
    String? customerId,
    int? expectedVersion,
    required String displayName,
    String? phoneE164,
    required String intentId,
  }) async => const Result.success('c-3');

  @override
  Future<Result<String, CommandError>> addNote({
    required String brandId,
    required String customerId,
    required int expectedVersion,
    required String branchId,
    required String body,
    required String intentId,
  }) async => const Result.success('n-1');

  @override
  Future<Result<String, CommandError>> recordConsent({
    required String brandId,
    required String customerId,
    required int expectedVersion,
    required String consentType,
    required bool granted,
    required String intentId,
  }) async => const Result.success('co-1');

  @override
  Future<Result<String, CommandError>> eraseCustomer({
    required String brandId,
    required String customerId,
    required int expectedVersion,
    required String intentId,
  }) async {
    erasedId = customerId;
    return const Result.success('ERASED');
  }

  @override
  Future<Result<String, CommandError>> importCsvBatch({
    required String brandId,
    required bool purposeNoticeAcked,
    required List<CrmCsvRow> rows,
    required String intentId,
  }) async {
    importedNoticeAcked = purposeNoticeAcked;
    importedRows = rows;
    return const Result.success('IMPORTED');
  }

  @override
  Future<Result<String, CommandError>> confirmAccountLink({
    required String linkRequestId,
    required bool consentGranted,
    required String intentId,
  }) async {
    linkedRequestId = linkRequestId;
    return const Result.success('LINKED');
  }
}

void main() {
  testWidgets(
    'AT-15 AT-34 shows purpose notice, erased label, book callback, and no marketing send',
    (tester) async {
      final repo = _FakeCrmRepo();
      String? bookedCustomerId;
      await tester.pumpWidget(
        ProviderScope(
          overrides: [crmRepositoryProvider.overrideWithValue(repo)],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('ar'),
            localizationsDelegates: appLocalizationDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: CrmScreen(
              brandId: 'b-1',
              onBookForCustomer: (id, _) => bookedCustomerId = id,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('تُستخدم بيانات العميلة لإدارة حجوزاتها لدى البراند فقط'),
        findsOneWidget,
      );
      expect(find.text('عميلة محذوفة'), findsOneWidget);
      expect(find.textContaining('تسويق'), findsNothing);
      await tester.tap(find.text('حجز لهذه العميلة'));
      expect(bookedCustomerId, 'c-1');
    },
  );

  testWidgets(
    'AT-15 CrmScreen imports CSV rows via CrmRepository and reloads list',
    (tester) async {
      final repo = _FakeCrmRepo();
      final cache =
          FeatureFlagsCache(
              load: () async => const PublicSettings(
                flags: {'crm_bulk_import': true},
                config: {},
              ),
            )
            ..value = const PublicSettings(
              flags: {'crm_bulk_import': true},
              config: {},
            );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            featureFlagsProvider.overrideWith((ref) => cache),
            crmRepositoryProvider.overrideWithValue(repo),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('ar'),
            localizationsDelegates: appLocalizationDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const CrmScreen(brandId: 'b-1'),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(repo.fetchCalls, 1);

      await tester.tap(find.text('استيراد CSV للعميلات'));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextField).last,
        'سارة أحمد,+201001234567\nمكررة,+201001234567',
      );
      await tester.tap(find.text('معاينة وفحص البيانات'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(CheckboxListTile));
      await tester.pumpAndSettle();
      await tester.tap(find.text('تأكيد الاستيراد'));
      await tester.pumpAndSettle();

      expect(repo.importedNoticeAcked, isTrue);
      expect(repo.importedRows, hasLength(1));
      expect(repo.importedRows.single.phoneE164, '+201001234567');
      expect(repo.fetchCalls, greaterThanOrEqualTo(2));
    },
  );
}
