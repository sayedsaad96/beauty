import 'package:beauty/app/app.dart' show appLocalizationDelegates;
import 'package:beauty/app/router/guards.dart';
import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/core/time/cairo_time.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/account/data/account_repository.dart';
import 'package:beauty/features/account/domain/account_models.dart';
import 'package:beauty/features/account/presentation/account_deletion_screen.dart';
import 'package:beauty/features/account/presentation/data_export_screen.dart';
import 'package:beauty/features/account/presentation/edit_profile_screen.dart';
import 'package:beauty/features/account/presentation/help_support_screen.dart';
import 'package:beauty/features/account/presentation/legal_documents_hub_screen.dart';
import 'package:beauty/features/account/presentation/phone_change_screen.dart';
import 'package:beauty/features/auth/domain/auth_models.dart';
import 'package:beauty/features/legal/data/legal_documents_repository.dart';
import 'package:beauty/features/legal/domain/legal_document.dart';
import 'package:beauty/features/role_switch/domain/capabilities.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeAccountRepo implements AccountRepository {
  AccountProfile profile = const AccountProfile(
    userId: 'user-1',
    version: 3,
    displayName: 'ليلى عبد الحميد',
    phoneE164: '+201012345678',
    accountStatus: 'ACTIVE',
  );
  bool throwOnFetch = false;

  final updatedNames = <(String, String, int?)>[];
  final initiatedPhones = <String>[];
  final verifiedPhoneChanges = <(String, String)>[];
  final deletionRequests = <(String, int?)>[];
  final exportRequests = <String>[];

  Result<int, CommandError> Function(String name, String intentId)?
  onUpdateName;
  Result<bool, AuthOtpError> Function(String phone)? onInitiatePhone;
  Result<bool, AuthOtpError> Function(String phone, String code)? onVerifyPhone;
  Result<int, CommandError> Function(String intentId)? onDeletion;
  Result<int, CommandError> Function(String intentId)? onExport;

  @override
  Future<AccountProfile> fetchProfile() async {
    if (throwOnFetch) throw Exception('fetch failed');
    return profile;
  }

  @override
  Future<Result<int, CommandError>> updateDisplayName({
    required String displayName,
    required String intentId,
    int? expectedVersion,
  }) async {
    updatedNames.add((displayName, intentId, expectedVersion));
    return onUpdateName?.call(displayName, intentId) ?? const Result.success(4);
  }

  int reauthSends = 0;
  final reauthCodes = <String>[];
  Result<bool, AuthOtpError> Function(String code)? onReauth;

  @override
  Future<Result<bool, AuthOtpError>> sendPhoneChangeReauth() async {
    reauthSends++;
    return const Result.success(true);
  }

  @override
  Future<Result<bool, AuthOtpError>> verifyPhoneChangeReauth(
    String code,
  ) async {
    reauthCodes.add(code);
    return onReauth?.call(code) ?? const Result.success(true);
  }

  @override
  Future<Result<bool, AuthOtpError>> initiatePhoneChange(
    String newPhoneE164,
  ) async {
    initiatedPhones.add(newPhoneE164);
    return onInitiatePhone?.call(newPhoneE164) ?? const Result.success(true);
  }

  @override
  Future<Result<bool, AuthOtpError>> verifyPhoneChange({
    required String newPhoneE164,
    required String code,
  }) async {
    verifiedPhoneChanges.add((newPhoneE164, code));
    return onVerifyPhone?.call(newPhoneE164, code) ??
        const Result.success(true);
  }

  @override
  Future<Result<int, CommandError>> requestAccountDeletion({
    required String intentId,
    int? expectedVersion,
  }) async {
    deletionRequests.add((intentId, expectedVersion));
    return onDeletion?.call(intentId) ?? const Result.success(4);
  }

  @override
  Future<Result<int, CommandError>> requestDataExport({
    required String intentId,
  }) async {
    exportRequests.add(intentId);
    return onExport?.call(intentId) ?? const Result.success(1);
  }
}

class _FakeLegalRepo implements LegalDocumentsRepository {
  @override
  Future<LegalDocument?> fetchLatestDocument(
    LegalDocType docType, {
    String locale = 'ar',
  }) async => LegalDocument(
    id: '11111111-1111-4111-8111-111111111111',
    docType: docType,
    version: 2,
    locale: locale,
    bodyMd: 'نص وثيقة ${docType.apiValue} المنشور.',
    publishedAt: DateTime.utc(2026, 12, 5),
  );

  @override
  Future<OnboardingLegalBundle?> fetchLatestOnboardingDocuments({
    String locale = 'ar',
  }) async => null;
}

Widget _wrap(
  Widget child, {
  _FakeAccountRepo? accountRepo,
  _FakeLegalRepo? legalRepo,
}) => ProviderScope(
  overrides: [
    if (accountRepo != null)
      accountRepositoryProvider.overrideWithValue(accountRepo),
    if (legalRepo != null)
      legalDocumentsRepositoryProvider.overrideWithValue(legalRepo),
  ],
  child: MaterialApp(
    theme: AppTheme.light(),
    locale: const Locale('ar'),
    localizationsDelegates: appLocalizationDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: child,
  ),
);

void main() {
  setUpAll(() async {
    await initializeTimeFormatting();
  });

  test(
    'guards protect authenticated account management routes from guests',
    () {
      for (final path in [
        '/account/profile',
        '/account/phone',
        '/account/deletion',
        '/account/export',
      ]) {
        expect(
          evaluateRouteGuard(path, UserCapabilities.guest),
          RouteGuardOutcome.restrictedSignIn,
        );
        expect(
          evaluateRouteGuard(
            path,
            const UserCapabilities(isAuthenticated: true, isClient: true),
          ),
          RouteGuardOutcome.allow,
        );
      }
      expect(
        evaluateRouteGuard('/account/help', UserCapabilities.guest),
        RouteGuardOutcome.allow,
      );
      expect(
        evaluateRouteGuard('/account/legal', UserCapabilities.guest),
        RouteGuardOutcome.allow,
      );
    },
  );

  testWidgets('EditProfileScreen validates, retries on error, and saves name', (
    tester,
  ) async {
    final repo = _FakeAccountRepo()..throwOnFetch = true;
    await tester.pumpWidget(
      _wrap(const EditProfileScreen(), accountRepo: repo),
    );
    await tester.pumpAndSettle();
    expect(find.text('حاولي مرة أخرى'), findsOneWidget);

    repo.throwOnFetch = false;
    await tester.tap(find.text('حاولي مرة أخرى'));
    await tester.pumpAndSettle();
    expect(find.text('ليلى عبد الحميد'), findsOneWidget);

    // Rejects too-short name
    await tester.enterText(find.byType(TextField), 'أ');
    await tester.tap(find.text('حفظ'));
    await tester.pump();
    expect(
      find.text('أدخلي اسماً صحيحاً بين حرفين و٦٠ حرفاً.'),
      findsOneWidget,
    );
    expect(repo.updatedNames, isEmpty);

    // Saves valid trimmed name with expected version
    await tester.enterText(find.byType(TextField), '  ندى سمير  ');
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();

    expect(repo.updatedNames, hasLength(1));
    expect(repo.updatedNames.single.$1, 'ندى سمير');
    expect(repo.updatedNames.single.$3, 3);
    expect(find.text('تم تحديث الاسم بنجاح.'), findsOneWidget);
  });

  testWidgets(
    'AT-42 PhoneChangeScreen requires OTP on the new number and rejects same number',
    (tester) async {
      final repo = _FakeAccountRepo();
      var changed = false;

      await tester.pumpWidget(
        _wrap(
          PhoneChangeScreen(onChanged: () => changed = true),
          accountRepo: repo,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('•••• 5678'), findsOneWidget);

      expect(find.text('إرسال رمز التحقق للرقم الجديد'), findsNothing);
      await tester.tap(find.text('إرسال رمز التحقق للرقم الحالي'));
      await tester.pumpAndSettle();
      expect(repo.reauthSends, 1);
      repo.onReauth = (_) => const Result.failure(AuthOtpError.wrongCode);
      await tester.enterText(find.byType(TextField), '000000');
      await tester.tap(find.text('تأكيد الرقم الحالي'));
      await tester.pump();
      expect(repo.initiatedPhones, isEmpty);
      expect(find.text('إرسال رمز التحقق للرقم الجديد'), findsNothing);
      repo.onReauth = (_) => const Result.success(true);
      await tester.enterText(find.byType(TextField), '123456');
      await tester.tap(find.text('تأكيد الرقم الحالي'));
      await tester.pumpAndSettle();
      expect(repo.reauthCodes, ['000000', '123456']);
      // Rejects identical number
      await tester.enterText(find.byType(TextField), '01012345678');
      await tester.tap(find.text('إرسال رمز التحقق للرقم الجديد'));
      await tester.pump();
      expect(find.text('الرقم الجديد مطابق لرقمكِ الحالي.'), findsOneWidget);
      expect(repo.initiatedPhones, isEmpty);

      // Sends OTP to new Egyptian number
      await tester.enterText(find.byType(TextField), '01123456789');
      await tester.tap(find.text('إرسال رمز التحقق للرقم الجديد'));
      await tester.pumpAndSettle();
      expect(repo.initiatedPhones, ['+201123456789']);
      expect(find.text('أدخلي رمز التحقق المرسل للرقم الجديد'), findsOneWidget);

      // Wrong OTP is rejected before updating
      repo.onVerifyPhone = (_, _) =>
          const Result.failure(AuthOtpError.wrongCode);
      await tester.enterText(find.byType(TextField), '000000');
      await tester.tap(find.text('تأكيد تغيير الرقم'));
      await tester.pump();
      expect(changed, isFalse);
      expect(
        find.text('رمز التحقق غير صحيح. تأكدي من الأرقام الستة وحاولي مجدداً.'),
        findsOneWidget,
      );

      // Valid OTP completes phone change
      repo.onVerifyPhone = (_, _) => const Result.success(true);
      await tester.enterText(find.byType(TextField), '654321');
      await tester.tap(find.text('تأكيد تغيير الرقم'));
      await tester.pumpAndSettle();
      expect(changed, isTrue);
      expect(repo.verifiedPhoneChanges.last, ('+201123456789', '654321'));
      expect(find.text('تم تحديث رقم هاتفكِ بنجاح.'), findsOneWidget);
    },
  );

  testWidgets(
    'AccountDeletionScreen explains consequences, requires confirmation, and shows pending state',
    (tester) async {
      final repo = _FakeAccountRepo();
      await tester.pumpWidget(
        _wrap(const AccountDeletionScreen(), accountRepo: repo),
      );
      await tester.pumpAndSettle();

      expect(
        find.text(
          'تُحفظ سجلات الحجوزات والاتفاقات المكتملة وفق السياسة القانونية والتنظيمية.',
        ),
        findsOneWidget,
      );

      await tester.tap(find.text('طلب حذف الحساب'));
      await tester.pumpAndSettle();
      expect(find.text('تأكيد طلب حذف الحساب'), findsOneWidget);

      await tester.tap(find.text('طلب حذف الحساب').last);
      await tester.pumpAndSettle();

      expect(repo.deletionRequests, hasLength(1));
      expect(repo.deletionRequests.single.$2, 3);
      expect(find.text('طلب حذف الحساب قيد المعالجة'), findsOneWidget);
    },
  );

  testWidgets(
    'DataExportScreen records request and handles unavailable backend',
    (tester) async {
      final repo = _FakeAccountRepo()
        ..onExport = (_) => const Result.failure(
          CommandError(
            code: 'NOT_FOUND',
            messageKey: 'COMMAND_NOT_FOUND',
            retryable: false,
          ),
        );
      await tester.pumpWidget(
        _wrap(const DataExportScreen(), accountRepo: repo),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('إرسال طلب تصدير البيانات'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'خدمة طلب التصدير غير مفعّلة على الخادم بعد. يمكنكِ التواصل مع الدعم للمساعدة.',
        ),
        findsOneWidget,
      );

      repo.onExport = (_) => const Result.success(1);
      await tester.tap(find.text('إرسال طلب تصدير البيانات'));
      await tester.pumpAndSettle();
      expect(find.text('تم تسجيل طلب التصدير'), findsOneWidget);
      expect(repo.exportRequests, hasLength(2));
      expect(repo.exportRequests[0], repo.exportRequests[1]);
    },
  );

  testWidgets(
    'HelpSupportScreen shows FAQs and launches WhatsApp/Email externally',
    (tester) async {
      final launched = <Uri>[];
      await tester.pumpWidget(
        _wrap(
          HelpSupportScreen(
            urlLauncher: (uri) async {
              launched.add(uri);
              return true;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('كيف أؤكد موعد الحجز والعربون؟'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('تواصل عبر واتساب'), 200);
      await tester.tap(find.text('تواصل عبر واتساب'));
      await tester.pump();
      await tester.tap(find.text('مراسلة عبر البريد الإلكتروني'));
      await tester.pump();

      expect(launched, hasLength(2));
      expect(launched[0].host, 'wa.me');
      expect(launched[1].scheme, 'mailto');
    },
  );

  testWidgets('LegalDocumentsHubScreen opens versioned LegalDocumentSheet', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(const LegalDocumentsHubScreen(), legalRepo: _FakeLegalRepo()),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('شروط الاستخدام'));
    await tester.pumpAndSettle();
    expect(find.text('الإصدار ٢'), findsOneWidget);
    expect(find.text('نص وثيقة TERMS المنشور.'), findsOneWidget);
  });
}
