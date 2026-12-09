import 'package:beauty/app/app.dart' show appLocalizationDelegates;
import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/core/time/cairo_time.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/auth/data/auth_repository.dart';
import 'package:beauty/features/auth/domain/auth_models.dart';
import 'package:beauty/features/auth/presentation/auth_controller.dart';
import 'package:beauty/features/auth/presentation/phone_auth_screen.dart';
import 'package:beauty/features/legal/data/legal_documents_repository.dart';
import 'package:beauty/features/legal/domain/legal_document.dart';
import 'package:beauty/features/legal/presentation/legal_document_sheet.dart';
import 'package:beauty/features/onboarding/presentation/client_profile_onboarding_screen.dart';
import 'package:beauty/features/onboarding/presentation/splash_screen.dart';
import 'package:beauty/features/onboarding/presentation/welcome_screen.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _FakeAuthRepository implements AuthRepository {
  AuthSessionSummary? session;
  final sentPhones = <String>[];
  final verifiedCalls = <(String, String)>[];
  final updatedNames = <(String, String, int?)>[];
  final acceptedConsents = <(String, String, String, int?)>[];
  int signOutCount = 0;

  Result<bool, AuthOtpError> Function(String phone)? onSendOtp;
  Result<AuthSessionSummary, AuthOtpError> Function(String phone, String code)?
  onVerifyOtp;
  Future<AccountOnboardingStatus> Function()? onFetchOnboarding;
  Result<int, CommandError> Function(String name, String intentId)?
  onUpdateName;
  Result<int, CommandError> Function(
    LegalDocument terms,
    LegalDocument privacy,
    String intentId,
  )?
  onAcceptConsents;

  @override
  AuthSessionSummary? currentSession() => session;

  @override
  Future<Result<bool, AuthOtpError>> sendOtp(String phoneE164) async {
    sentPhones.add(phoneE164);
    return onSendOtp?.call(phoneE164) ?? const Result.success(true);
  }

  @override
  Future<Result<AuthSessionSummary, AuthOtpError>> verifyOtp({
    required String phoneE164,
    required String code,
  }) async {
    verifiedCalls.add((phoneE164, code));
    final result =
        onVerifyOtp?.call(phoneE164, code) ??
        Result.success(
          AuthSessionSummary(userId: 'user-1', phoneE164: phoneE164),
        );
    if (result.isSuccess) session = result.value;
    return result;
  }

  @override
  Future<AccountOnboardingStatus> fetchOnboardingStatus() async {
    if (onFetchOnboarding != null) return onFetchOnboarding!();
    return const AccountOnboardingStatus(
      userId: 'user-1',
      profileVersion: 1,
      hasTermsConsent: false,
      hasPrivacyConsent: false,
    );
  }

  @override
  Future<Result<int, CommandError>> updateDisplayName({
    required String displayName,
    required String intentId,
    int? expectedVersion,
  }) async {
    updatedNames.add((displayName, intentId, expectedVersion));
    return onUpdateName?.call(displayName, intentId) ?? const Result.success(2);
  }

  @override
  Future<Result<int, CommandError>> acceptOnboardingConsents({
    required LegalDocument terms,
    required LegalDocument privacy,
    required String intentId,
    int? expectedVersion,
  }) async {
    acceptedConsents.add((terms.id, privacy.id, intentId, expectedVersion));
    return onAcceptConsents?.call(terms, privacy, intentId) ??
        const Result.success(3);
  }

  @override
  Future<void> signOut() async {
    signOutCount++;
    session = null;
  }
}

class _FakeLegalRepository implements LegalDocumentsRepository {
  _FakeLegalRepository({this.bundle, this.shouldThrow = false});

  OnboardingLegalBundle? bundle;
  bool shouldThrow;
  int fetchCount = 0;

  @override
  Future<OnboardingLegalBundle?> fetchLatestOnboardingDocuments({
    String locale = 'ar',
  }) async {
    fetchCount++;
    if (shouldThrow) throw Exception('network');
    return bundle;
  }

  @override
  Future<LegalDocument?> fetchLatestDocument(
    LegalDocType docType, {
    String locale = 'ar',
  }) async {
    if (shouldThrow) throw Exception('network');
    return switch (docType) {
      LegalDocType.terms => bundle?.terms,
      LegalDocType.privacy => bundle?.privacy,
      _ => null,
    };
  }
}

final _sampleBundle = OnboardingLegalBundle(
  terms: LegalDocument(
    id: '11111111-1111-4111-8111-111111111111',
    docType: LegalDocType.terms,
    version: 2,
    locale: 'ar',
    bodyMd: 'نص شروط الاستخدام الرسمي لمنصة بيوتي.',
    publishedAt: DateTime.utc(2026, 12, 1, 10),
  ),
  privacy: LegalDocument(
    id: '22222222-2222-4222-8222-222222222222',
    docType: LegalDocType.privacy,
    version: 3,
    locale: 'ar',
    bodyMd: 'نص سياسة الخصوصية الرسمي لمنصة بيوتي.',
    publishedAt: DateTime.utc(2026, 12, 2, 10),
  ),
);

Widget _wrap(
  Widget child, {
  _FakeAuthRepository? authRepo,
  _FakeLegalRepository? legalRepo,
  int resendSeconds = 60,
  bool disableAnimations = false,
}) => ProviderScope(
  overrides: [
    if (authRepo != null) authRepositoryProvider.overrideWithValue(authRepo),
    if (legalRepo != null)
      legalDocumentsRepositoryProvider.overrideWithValue(legalRepo),
    authResendDurationSecondsProvider.overrideWithValue(resendSeconds),
  ],
  child: MaterialApp(
    theme: AppTheme.light(),
    locale: const Locale('ar'),
    localizationsDelegates: appLocalizationDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    builder: (context, inner) => MediaQuery(
      data: MediaQuery.of(context)
          .copyWith(disableAnimations: disableAnimations),
      child: inner!,
    ),
    home: child,
  ),
);

void main() {
  setUpAll(() async {
    await initializeTimeFormatting();
  });

  group('unit helpers', () {
    test('normalizes Egyptian numbers typed with or without leading zero', () {
      expect(normalizePhoneFieldInput('1012345678'), '+201012345678');
      expect(normalizePhoneFieldInput('01012345678'), '+201012345678');
      expect(normalizePhoneFieldInput('٠١٠١٢٣٤٥٦٧٨'), '+201012345678');
      expect(normalizePhoneFieldInput('+201012345678'), '+201012345678');
      expect(normalizePhoneFieldInput('010 1234 5678'), '+201012345678');
      expect(
        () => normalizePhoneFieldInput('0212345678'),
        throwsFormatException,
      );
    });

    test('sanitizes returnTo routes to safe internal targets only', () {
      expect(sanitizeReturnTo('/brands/noor/book'), '/brands/noor/book');
      expect(sanitizeReturnTo('https://evil.example'), isNull);
      expect(sanitizeReturnTo('//evil.example/path'), isNull);
      expect(sanitizeReturnTo('/auth/phone'), isNull);
      expect(sanitizeReturnTo(''), isNull);
    });

    test('maps AuthException error codes and statuses accurately', () {
      expect(
        mapAuthException(
          const AuthException('RATE_LIMITED', statusCode: '429'),
          isVerify: false,
        ),
        AuthOtpError.rateLimited,
      );
      expect(
        mapAuthException(
          const AuthException('expired', code: 'otp_expired'),
          isVerify: true,
        ),
        AuthOtpError.expired,
      );
      expect(
        mapAuthException(
          const AuthException('bad token', code: 'invalid_credentials'),
          isVerify: true,
        ),
        AuthOtpError.wrongCode,
      );
      expect(
        mapAuthException(
          const AuthException('sms failed', code: 'sms_send_failed'),
          isVerify: false,
        ),
        AuthOtpError.sendFailed,
      );
    });
  });

  group('Splash & Welcome (AU-01, AU-02)', () {
    testWidgets(
      'Splash renders arch motif, foil wordmark and respects reduced motion',
      (tester) async {
        var continued = false;
        await tester.pumpWidget(
          _wrap(
            SplashScreen(onContinue: () => continued = true),
            disableAnimations: true,
          ),
        );
        await tester.pump();
        expect(find.text('BEAUTY STUDIO'), findsOneWidget);
        expect(find.text('ابدئي الرحلة'), findsOneWidget);
        await tester.tap(find.text('ابدئي الرحلة'));
        expect(continued, isTrue);
      },
    );

    testWidgets(
      'AT-01 guest browse precondition: Welcome lets guest reach Home without demo role cards',
      (tester) async {
        var browsedAsGuest = false;
        var startedSignIn = false;
        await tester.pumpWidget(
          _wrap(
            WelcomeScreen(
              onBrowseAsGuest: () => browsedAsGuest = true,
              onSignIn: () => startedSignIn = true,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('دخول التجربة الجاهزة'), findsNothing);
        expect(find.text('استكشفي الخدمات كضيفة بدون تسجيل'), findsOneWidget);
        expect(find.text('تسجيل الدخول أو إنشاء حساب'), findsOneWidget);

        await tester.tap(find.text('استكشفي الخدمات كضيفة بدون تسجيل'));
        expect(browsedAsGuest, isTrue);
        expect(startedSignIn, isFalse);
      },
    );
  });

  group('Phone & OTP flow (AU-04, AU-05, NS-01)', () {
    testWidgets('shows invalid number error before contacting backend', (
      tester,
    ) async {
      final repo = _FakeAuthRepository();
      await tester.pumpWidget(_wrap(const PhoneAuthScreen(), authRepo: repo));
      await tester.enterText(find.byType(TextField), '0212345678');
      await tester.tap(find.text('إرسال رمز التحقق'));
      await tester.pumpAndSettle();

      expect(repo.sentPhones, isEmpty);
      expect(
        find.text(
          'أدخلي رقم موبايل مصري صحيح (يبدأ بـ 010 أو 011 أو 012 أو 015).',
        ),
        findsOneWidget,
      );
    });

    testWidgets(
      'shows send failed, rate limit lockout, and offline banners on send',
      (tester) async {
        for (final scenario in [
          (
            AuthOtpError.sendFailed,
            'تعذّر إرسال رمز التحقق الآن. حاولي مرة أخرى بعد قليل.',
          ),
          (AuthOtpError.rateLimited, 'تم تقييد المحاولات مؤقتاً'),
          (AuthOtpError.networkError, 'الاتصال بالإنترنت غير متاح'),
        ]) {
          final repo = _FakeAuthRepository()
            ..onSendOtp = (_) => Result.failure(scenario.$1);
          await tester.pumpWidget(
            _wrap(PhoneAuthScreen(key: ValueKey(scenario.$1)), authRepo: repo),
          );
          await tester.enterText(find.byType(TextField), '01012345678');
          await tester.tap(find.text('إرسال رمز التحقق'));
          await tester.pumpAndSettle();

          expect(find.text(scenario.$2), findsOneWidget);
        }
      },
    );

    testWidgets('renders every OTP verify error state and resend timer', (
      tester,
    ) async {
      final repo = _FakeAuthRepository();
      await tester.pumpWidget(
        _wrap(
          const PhoneAuthScreen(returnTo: '/brands/noor/book'),
          authRepo: repo,
          resendSeconds: 2,
        ),
      );
      expect(
        find.text(
          'بعد تأكيد رقم هاتفكِ سنعيدكِ تلقائياً لمتابعة ما كنتِ تقومين به.',
        ),
        findsOneWidget,
      );

      await tester.enterText(find.byType(TextField), '٠١٠١٢٣٤٥٦٧٨');
      await tester.tap(find.text('إرسال رمز التحقق'));
      await tester.pump();
      expect(repo.sentPhones, ['+201012345678']);
      expect(find.text('تأكيد رمز التحقق'), findsOneWidget);
      expect(find.text('إعادة الإرسال خلال ٢ ثانية'), findsOneWidget);

      // Incomplete code (< 6 digits)
      await tester.enterText(find.byType(TextField), '123');
      await tester.tap(find.text('تأكيد الرمز والمتابعة'));
      await tester.pump();
      expect(find.text('أدخلي رمز التحقق المكوّن من ٦ أرقام.'), findsOneWidget);

      // Wrong code
      repo.onVerifyOtp = (_, _) => const Result.failure(AuthOtpError.wrongCode);
      await tester.enterText(find.byType(TextField), '123456');
      await tester.tap(find.text('تأكيد الرمز والمتابعة'));
      await tester.pump();
      expect(
        find.text('رمز التحقق غير صحيح. تأكدي من الأرقام الستة وحاولي مجدداً.'),
        findsOneWidget,
      );

      // Expired code
      repo.onVerifyOtp = (_, _) => const Result.failure(AuthOtpError.expired);
      await tester.tap(find.text('تأكيد الرمز والمتابعة'));
      await tester.pump();
      expect(
        find.text('انتهت صلاحية رمز التحقق. اطلبي رمزاً جديداً للمتابعة.'),
        findsOneWidget,
      );

      // Network error
      repo.onVerifyOtp = (_, _) =>
          const Result.failure(AuthOtpError.networkError);
      await tester.tap(find.text('تأكيد الرمز والمتابعة'));
      await tester.pump();
      expect(find.text('الاتصال بالإنترنت غير متاح'), findsOneWidget);

      // Resend becomes enabled after countdown finishes
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('إعادة إرسال الرمز'), findsOneWidget);
      await tester.tap(find.text('إعادة إرسال الرمز'));
      await tester.pump();
      expect(repo.sentPhones, hasLength(2));

      // Lockout from RATE_LIMITED disables verification
      repo.onVerifyOtp = (_, _) =>
          const Result.failure(AuthOtpError.rateLimited);
      await tester.tap(find.text('تأكيد الرمز والمتابعة'));
      await tester.pump();
      expect(find.text('تم تقييد المحاولات مؤقتاً'), findsOneWidget);

      // Edit phone returns to phone entry
      await tester.tap(find.text('تعديل رقم الهاتف'));
      await tester.pumpAndSettle();
      expect(find.text('أدخلي رقم الموبايل المصري'), findsOneWidget);
    });

    testWidgets('existing user skips onboarding and preserves returnTo', (
      tester,
    ) async {
      final repo = _FakeAuthRepository()
        ..onFetchOnboarding = () async => const AccountOnboardingStatus(
          userId: 'user-1',
          profileVersion: 4,
          displayName: 'ليلى عبد الحميد',
          phoneE164: '+201012345678',
          hasTermsConsent: true,
          hasPrivacyConsent: true,
        );
      String? returnedRoute;
      var onboardingTriggered = false;

      await tester.pumpWidget(
        _wrap(
          PhoneAuthScreen(
            returnTo: '/brands/noor/book',
            onExistingUserSignedIn: (route) => returnedRoute = route,
            onNeedsOnboarding: (_, _) => onboardingTriggered = true,
          ),
          authRepo: repo,
          resendSeconds: 0,
        ),
      );

      await tester.enterText(find.byType(TextField), '01012345678');
      await tester.tap(find.text('إرسال رمز التحقق'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), '654321');
      await tester.tap(find.text('تأكيد الرمز والمتابعة'));
      await tester.pumpAndSettle();

      expect(onboardingTriggered, isFalse);
      expect(returnedRoute, '/brands/noor/book');
    });
  });

  group('Client profile onboarding & legal documents (AU-06, AT-42)', () {
    testWidgets(
      'AT-42 new user records display name and versioned legal consents with idempotent retry',
      (tester) async {
        final authRepo = _FakeAuthRepository();
        final legalRepo = _FakeLegalRepository(bundle: _sampleBundle);
        String? completedReturn;

        // First consent call fails with transport failure; retry must keep the
        // same intent ID and skip re-sending updateDisplayName.
        var consentAttempts = 0;
        authRepo.onAcceptConsents = (_, _, _) {
          consentAttempts++;
          if (consentAttempts == 1) {
            return const Result.failure(
              CommandError(
                code: 'TRANSPORT_FAILURE',
                messageKey: 'COMMAND_TRANSPORT_FAILURE',
                retryable: false,
              ),
            );
          }
          return const Result.success(3);
        };

        await tester.pumpWidget(
          _wrap(
            ClientProfileOnboardingScreen(
              returnTo: '/saves',
              onCompleted: (route) => completedReturn = route,
            ),
            authRepo: authRepo,
            legalRepo: legalRepo,
          ),
        );
        await tester.pumpAndSettle();

        // Validation when empty
        await tester.tap(find.text('حفظ ومتابعة'));
        await tester.pump();
        expect(
          find.text('أدخلي اسماً صحيحاً بين حرفين و٦٠ حرفاً.'),
          findsOneWidget,
        );
        expect(
          find.text(
            'يجب الموافقة على شروط الاستخدام وسياسة الخصوصية للمتابعة.',
          ),
          findsOneWidget,
        );

        // Open Terms legal document sheet and verify version & body
        await tester.tap(find.text('قراءة شروط الاستخدام'));
        await tester.pumpAndSettle();
        expect(find.text('الإصدار ٢'), findsOneWidget);
        expect(
          find.text('نص شروط الاستخدام الرسمي لمنصة بيوتي.'),
          findsOneWidget,
        );
        Navigator.of(tester.element(find.text('الإصدار ٢'))).pop();
        await tester.pumpAndSettle();

        // Enter valid name and accept consents
        await tester.enterText(find.byType(TextField), '  سارة محمود  ');
        await tester.tap(find.byType(CheckboxListTile));
        await tester.pump();
        await tester.tap(find.text('حفظ ومتابعة'));
        await tester.pumpAndSettle();

        // First attempt: profile succeeded, consent had transport failure
        expect(authRepo.updatedNames, hasLength(1));
        expect(authRepo.updatedNames.single.$1, 'سارة محمود');
        expect(find.text('الاتصال بالإنترنت غير متاح'), findsOneWidget);

        // Retry: reuses consent intentId and does not re-send profile update
        await tester.tap(find.text('حفظ ومتابعة'));
        await tester.pumpAndSettle();

        expect(authRepo.updatedNames, hasLength(1));
        expect(authRepo.acceptedConsents, hasLength(2));
        expect(authRepo.acceptedConsents[0].$1, _sampleBundle.terms.id);
        expect(authRepo.acceptedConsents[0].$2, _sampleBundle.privacy.id);
        expect(
          authRepo.acceptedConsents[0].$3,
          authRepo.acceptedConsents[1].$3,
        );
        expect(completedReturn, '/saves');
      },
    );

    testWidgets(
      'reloads legal documents when server reports outdated version',
      (tester) async {
        final authRepo = _FakeAuthRepository()
          ..onAcceptConsents = (_, _, _) => const Result.failure(
            CommandError(
              code: 'VALIDATION_ERROR',
              messageKey: 'LEGAL_DOCUMENT_VERSION_OUTDATED',
              retryable: false,
            ),
          );
        final legalRepo = _FakeLegalRepository(bundle: _sampleBundle);

        await tester.pumpWidget(
          _wrap(
            ClientProfileOnboardingScreen(onCompleted: (_) {}),
            authRepo: authRepo,
            legalRepo: legalRepo,
          ),
        );
        await tester.pumpAndSettle();
        expect(legalRepo.fetchCount, 1);

        await tester.enterText(find.byType(TextField), 'منى أحمد');
        await tester.tap(find.byType(CheckboxListTile));
        await tester.pump();
        await tester.tap(find.text('حفظ ومتابعة'));
        await tester.pumpAndSettle();

        expect(legalRepo.fetchCount, 2);
        expect(
          find.text(
            'تم تحديث النصوص القانونية. يرجى مراجعة الإصدار الجديد ثم المحاولة مرة أخرى.',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets('LegalDocumentSheet shows error and empty states with retry', (
      tester,
    ) async {
      final legalRepo = _FakeLegalRepository(shouldThrow: true);
      await tester.pumpWidget(
        _wrap(
          const Scaffold(
            body: LegalDocumentSheet(docType: LegalDocType.privacy),
          ),
          legalRepo: legalRepo,
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.text(
          'تعذّر تحميل النصوص القانونية المنشورة الآن. حاولي إعادة التحميل.',
        ),
        findsOneWidget,
      );

      legalRepo.shouldThrow = false;
      await tester.tap(find.text('حاولي مرة أخرى'));
      await tester.pumpAndSettle();
      expect(find.text('النص القانوني غير متاح حالياً.'), findsOneWidget);
    });
  });
}
