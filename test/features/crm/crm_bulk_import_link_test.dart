import 'package:beauty/app/app.dart';
import 'package:beauty/core/flags/feature_flags.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/crm/bulk_import/domain/crm_csv_validator.dart';
import 'package:beauty/features/crm/bulk_import/presentation/client_account_link_sheet.dart';
import 'package:beauty/features/crm/bulk_import/presentation/crm_bulk_import_sheet.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test(
    'AT-15 validateCrmCsv validates Egyptian phones and detects duplicates',
    () {
      const csv = '''
display_name,phone
سارة أحمد,+201001234567
منى علي,01112223334
مكررة,+201001234567
خاطئة,12345
ا,+201223334445
''';
      final result = validateCrmCsv(csv);
      expect(result.validRows, hasLength(2));
      expect(result.validRows.first.phoneE164, '+201001234567');
      expect(result.errors, hasLength(3));
    },
  );

  testWidgets(
    'AT-15 AT-34 CrmBulkImportSheet requires purpose notice and previews rows',
    (tester) async {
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
      List<CrmCsvRow>? imported;

      await tester.pumpWidget(
        ProviderScope(
          overrides: [featureFlagsProvider.overrideWith((ref) => cache)],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('ar'),
            localizationsDelegates: appLocalizationDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: CrmBulkImportSheet(
                onConfirmImport: (rows) => imported = rows,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byType(TextField),
        'سارة أحمد,+201001234567\nخاطئة,999',
      );
      await tester.tap(find.text('معاينة وفحص البيانات'));
      await tester.pumpAndSettle();
      expect(find.textContaining('صفوف صالحة: 1'), findsOneWidget);
      expect(find.textContaining('أخطاء: 1'), findsOneWidget);

      await tester.tap(find.byType(CheckboxListTile));
      await tester.pumpAndSettle();
      await tester.tap(find.text('تأكيد الاستيراد'));
      await tester.pumpAndSettle();
      expect(imported, hasLength(1));
    },
  );

  testWidgets(
    'AT-34 ClientAccountLinkSheet requires OTP proof and explicit consent',
    (tester) async {
      String? code;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('ar'),
          localizationsDelegates: appLocalizationDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: ClientAccountLinkSheet(
              brandName: 'استوديو نور',
              onConfirmLink: (c) => code = c,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        tester.widget<AppButton>(find.byType(AppButton)).onPressed,
        isNull,
      );
      await tester.enterText(find.byType(TextField), '123456');
      await tester.pumpAndSettle();
      expect(
        tester.widget<AppButton>(find.byType(AppButton)).onPressed,
        isNull,
      );

      await tester.tap(find.byType(CheckboxListTile));
      await tester.pumpAndSettle();
      await tester.tap(find.text('تأكيد الربط'));
      await tester.pumpAndSettle();
      expect(code, '123456');
    },
  );

  testWidgets(
    'AT-34 ClientAccountLinkSheet calls server link callback with consent after OTP',
    (tester) async {
      String? linkedRequestId;
      bool? linkedConsent;
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('ar'),
            localizationsDelegates: appLocalizationDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: Scaffold(
              body: ClientAccountLinkSheet(
                brandName: 'استوديو نور',
                linkRequestId: 'link-req-1',
                onConfirmServerLink: (reqId, consent) async {
                  linkedRequestId = reqId;
                  linkedConsent = consent;
                  return const Result.success('LINKED');
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField), '654321');
      await tester.pumpAndSettle();
      await tester.tap(find.byType(CheckboxListTile));
      await tester.pumpAndSettle();
      await tester.tap(find.text('تأكيد الربط'));
      await tester.pumpAndSettle();

      expect(linkedRequestId, 'link-req-1');
      expect(linkedConsent, isTrue);
      expect(find.text('تم تأكيد ربط الحساب بنجاح.'), findsOneWidget);
    },
  );
}
