import 'dart:io';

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
import 'package:beauty/features/onboarding/presentation/client_profile_onboarding_screen.dart';
import 'package:beauty/features/onboarding/presentation/splash_screen.dart';
import 'package:beauty/features/onboarding/presentation/welcome_screen.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _capture = ValueKey('auth-golden-capture');

class _StubAuthRepo implements AuthRepository {
  @override
  AuthSessionSummary? currentSession() => null;

  @override
  Future<Result<bool, AuthOtpError>> sendOtp(String phoneE164) async =>
      const Result.success(true);

  @override
  Future<Result<AuthSessionSummary, AuthOtpError>> verifyOtp({
    required String phoneE164,
    required String code,
  }) async => Result.success(
    AuthSessionSummary(userId: 'user-1', phoneE164: phoneE164),
  );

  @override
  Future<AccountOnboardingStatus> fetchOnboardingStatus() async =>
      const AccountOnboardingStatus(
        userId: 'user-1',
        profileVersion: 1,
        hasTermsConsent: false,
        hasPrivacyConsent: false,
      );

  @override
  Future<Result<int, CommandError>> updateDisplayName({
    required String displayName,
    required String intentId,
    int? expectedVersion,
  }) async => const Result.success(2);

  @override
  Future<Result<int, CommandError>> acceptOnboardingConsents({
    required LegalDocument terms,
    required LegalDocument privacy,
    required String intentId,
    int? expectedVersion,
  }) async => const Result.success(3);

  @override
  Future<void> signOut() async {}
}

class _StubLegalRepo implements LegalDocumentsRepository {
  static final _bundle = OnboardingLegalBundle(
    terms: LegalDocument(
      id: '11111111-1111-4111-8111-111111111111',
      docType: LegalDocType.terms,
      version: 1,
      locale: 'ar',
      bodyMd: 'شروط الاستخدام',
      publishedAt: DateTime.utc(2026, 12, 1),
    ),
    privacy: LegalDocument(
      id: '22222222-2222-4222-8222-222222222222',
      docType: LegalDocType.privacy,
      version: 1,
      locale: 'ar',
      bodyMd: 'سياسة الخصوصية',
      publishedAt: DateTime.utc(2026, 12, 1),
    ),
  );

  @override
  Future<OnboardingLegalBundle?> fetchLatestOnboardingDocuments({
    String locale = 'ar',
  }) async => _bundle;

  @override
  Future<LegalDocument?> fetchLatestDocument(
    LegalDocType docType, {
    String locale = 'ar',
  }) async => docType == LegalDocType.terms ? _bundle.terms : _bundle.privacy;
}

Future<void> _loadFonts() async {
  final fonts = {
    'IBMPlexSansArabic': [
      'IBMPlexSansArabic-Regular.ttf',
      'IBMPlexSansArabic-Medium.ttf',
      'IBMPlexSansArabic-SemiBold.ttf',
      'IBMPlexSansArabic-Bold.ttf',
    ],
    'Amiri': ['Amiri-Regular.ttf', 'Amiri-Bold.ttf'],
    'CormorantGaramond': ['CormorantGaramond-SemiBold.ttf'],
  };
  for (final entry in fonts.entries) {
    final loader = FontLoader(entry.key);
    for (final file in entry.value) {
      loader.addFont(rootBundle.load('assets/fonts/$file'));
    }
    await loader.load();
  }
  final icons = FontLoader('MaterialIcons')
    ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  await icons.load();
  final lucide = FontLoader('packages/lucide_icons_flutter/Lucide')
    ..addFont(
      rootBundle.load('packages/lucide_icons_flutter/assets/lucide.ttf'),
    );
  await lucide.load();
}

Future<void> _render(WidgetTester tester, Widget screen) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 780);
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        authRepositoryProvider.overrideWithValue(_StubAuthRepo()),
        legalDocumentsRepositoryProvider.overrideWithValue(_StubLegalRepo()),
        authResendDurationSecondsProvider.overrideWithValue(0),
      ],
      child: MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: AppTheme.light(),
        locale: const Locale('ar'),
        localizationsDelegates: appLocalizationDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: RepaintBoundary(key: _capture, child: screen),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() async {
    await initializeTimeFormatting();
    await _loadFonts();
  });

  final screens = <(String, Widget Function())>[
    ('splash', () => SplashScreen(onContinue: () {})),
    ('welcome', () => WelcomeScreen(onBrowseAsGuest: () {}, onSignIn: () {})),
    ('phone_auth', () => const PhoneAuthScreen()),
    (
      'client_onboarding',
      () => ClientProfileOnboardingScreen(onCompleted: (_) {}),
    ),
  ];

  for (final (name, builder) in screens) {
    testWidgets('$name is accessible in RTL and matches golden', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await _render(tester, builder());
      expect(
        Directionality.of(tester.element(find.byKey(_capture))),
        TextDirection.rtl,
      );
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      if (Platform.isWindows) {
        await expectLater(
          find.byKey(_capture),
          matchesGoldenFile('goldens/${name}_rtl.png'),
        );
      }
      semantics.dispose();
    });
  }
}
