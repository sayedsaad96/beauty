import 'package:beauty/app/app.dart' show appLocalizationDelegates;
import 'package:beauty/app/router/guards.dart';
import 'package:beauty/app/router/routes.dart';
import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/env/env.dart';
import 'package:beauty/core/env/env_provider.dart';
import 'package:beauty/core/links/attribution_token_store.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/core/time/cairo_time.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/account/presentation/account_hub_screen.dart';
import 'package:beauty/features/auth/data/auth_repository.dart';
import 'package:beauty/features/auth/domain/auth_models.dart';
import 'package:beauty/features/booking/data/booking_draft_store.dart';
import 'package:beauty/features/booking/domain/booking_models.dart';
import 'package:beauty/features/legal/domain/legal_document.dart';
import 'package:beauty/features/role_switch/data/capabilities_repository.dart';
import 'package:beauty/features/role_switch/domain/capabilities.dart';
import 'package:beauty/features/role_switch/presentation/role_switcher_sheet.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

const _testEnv = Env(
  supabaseUrl: 'https://example.invalid',
  supabasePublishableKey: 'placeholder',
  functionsUrl: 'https://example.invalid/functions',
  flavor: 'prod',
  linkDomain: 'example.invalid',
);

class _FakeCapabilitiesRepo implements CapabilitiesRepository {
  _FakeCapabilitiesRepo(this.capabilities);
  UserCapabilities capabilities;

  @override
  Future<UserCapabilities> fetchCapabilities() async => capabilities;
}

class _MemoryAttributionKv implements AttributionKeyValue {
  final Map<String, String> values = {};

  @override
  Future<void> delete(String key) async => values.remove(key);

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;
}

class _MemoryBookingDraftStore implements BookingDraftStore {
  int clearCalls = 0;

  @override
  Future<void> clear() async => clearCalls++;

  @override
  Future<BookingDraft?> readForResume({
    required String? resumeToken,
    required String? currentUserId,
    DateTime? now,
  }) async => null;

  @override
  Future<void> save(BookingDraft draft) async {}
}

class _MemoryExperienceStore implements LocalExperienceStore {
  ActiveExperienceSelection? stored;

  @override
  Future<ActiveExperienceSelection?> read() async => stored;

  @override
  Future<void> write(ActiveExperienceSelection selection) async {
    stored = selection;
  }

  @override
  Future<void> clear() async {
    stored = null;
  }
}

class _FakeAuthRepo implements AuthRepository {
  _FakeAuthRepo({this.session});
  AuthSessionSummary? session;
  int signOutCalls = 0;

  @override
  AuthSessionSummary? currentSession() => session;

  @override
  Future<Result<bool, AuthOtpError>> sendOtp(String phoneE164) async =>
      const Result.success(true);

  @override
  Future<Result<AuthSessionSummary, AuthOtpError>> verifyOtp({
    required String phoneE164,
    required String code,
  }) async =>
      Result.success(AuthSessionSummary(userId: 'u1', phoneE164: phoneE164));

  @override
  Future<AccountOnboardingStatus> fetchOnboardingStatus() async =>
      const AccountOnboardingStatus(
        userId: 'u1',
        profileVersion: 1,
        displayName: 'ليلى',
        hasTermsConsent: true,
        hasPrivacyConsent: true,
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
  Future<void> signOut() async {
    signOutCalls++;
    session = null;
  }
}

class _RouterHarness extends ConsumerStatefulWidget {
  const _RouterHarness({
    required this.initialLocation,
    this.onSystemExit,
    this.onRouterReady,
  });

  final String initialLocation;
  final VoidCallback? onSystemExit;
  final ValueChanged<GoRouter>? onRouterReady;

  @override
  ConsumerState<_RouterHarness> createState() => _RouterHarnessState();
}

class _RouterHarnessState extends ConsumerState<_RouterHarness> {
  late final GoRouter _router = createAppRouter(
    env: _testEnv,
    ref: ref,
    initialLocation: widget.initialLocation,
    onSystemExit: widget.onSystemExit,
  );

  @override
  void initState() {
    super.initState();
    widget.onRouterReady?.call(_router);
  }

  @override
  void dispose() {
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp.router(
    theme: AppTheme.light(),
    routerConfig: _router,
    locale: const Locale('ar'),
    localizationsDelegates: appLocalizationDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
  );
}

Widget _pumpRoutedApp({
  Key? key,
  required UserCapabilities capabilities,
  required String initialLocation,
  _MemoryExperienceStore? store,
  _FakeAuthRepo? authRepo,
  VoidCallback? onSystemExit,
  ValueChanged<GoRouter>? onRouterReady,
}) => ProviderScope(
  key: key,
  overrides: [
    envProvider.overrideWithValue(_testEnv),
    capabilitiesRepositoryProvider.overrideWithValue(
      _FakeCapabilitiesRepo(capabilities),
    ),
    localExperienceStoreProvider.overrideWithValue(
      store ?? _MemoryExperienceStore(),
    ),
    if (authRepo != null) ...[
      authRepositoryProvider.overrideWithValue(authRepo),
      currentAuthSessionProvider.overrideWithValue(authRepo.session),
    ],
  ],
  child: _RouterHarness(
    initialLocation: initialLocation,
    onSystemExit: onSystemExit,
    onRouterReady: onRouterReady,
  ),
);

void main() {
  setUpAll(() async {
    await initializeTimeFormatting();
  });

  const clientOnly = UserCapabilities(isAuthenticated: true, isClient: true);

  const untrustedMua = UserCapabilities(
    isAuthenticated: true,
    isClient: true,
    brandMemberships: [
      BrandMembershipCapability(
        brandId: 'brand-1',
        brandName: 'نور أرتستري',
        brandType: 'MAKEUP_ARTIST',
        memberRole: 'OWNER',
        isTrusted: false,
      ),
    ],
  );

  const trustedCenterAndModel = UserCapabilities(
    isAuthenticated: true,
    isClient: true,
    isModel: true,
    brandMemberships: [
      BrandMembershipCapability(
        brandId: 'brand-2',
        brandName: 'ميزون ليالي',
        brandType: 'BEAUTY_CENTER',
        memberRole: 'OWNER',
        branchIds: ['b1', 'b2'],
        isTrusted: true,
      ),
    ],
  );

  group('route guards & capabilities (AT-22, ADR-34)', () {
    test(
      'evaluateRouteGuard enforces capability matrix for every route group',
      () {
        expect(
          evaluateRouteGuard('/models/m-1', UserCapabilities.guest),
          RouteGuardOutcome.restrictedSignIn,
        );
        expect(
          evaluateRouteGuard('/models/m-1', clientOnly),
          RouteGuardOutcome.restrictedNotAllowed,
        );
        expect(
          evaluateRouteGuard('/castings/c-1', untrustedMua),
          RouteGuardOutcome.restrictedUntrustedBusiness,
        );
        expect(
          evaluateRouteGuard('/collabs/k-1', trustedCenterAndModel),
          RouteGuardOutcome.allow,
        );
        expect(
          evaluateRouteGuard('/mua/home', clientOnly),
          RouteGuardOutcome.restrictedPermissionDenied,
        );
        expect(
          evaluateRouteGuard('/mua/home', untrustedMua),
          RouteGuardOutcome.allow,
        );
        expect(
          evaluateRouteGuard('/center/branches', untrustedMua),
          RouteGuardOutcome.restrictedPermissionDenied,
        );
        expect(
          evaluateRouteGuard('/center/branches', trustedCenterAndModel),
          RouteGuardOutcome.allow,
        );
        expect(
          evaluateRouteGuard('/model/opportunities', clientOnly),
          RouteGuardOutcome.restrictedPermissionDenied,
        );
        expect(
          evaluateRouteGuard('/model/opportunities', trustedCenterAndModel),
          RouteGuardOutcome.allow,
        );
        expect(
          evaluateRouteGuard('/onboarding/brand', UserCapabilities.guest),
          RouteGuardOutcome.restrictedSignIn,
        );
        expect(
          evaluateRouteGuard('/onboarding/brand', clientOnly),
          RouteGuardOutcome.allow,
        );
      },
    );

    test(
      'local preference never grants a capability absent from server row',
      () {
        const revokedLocal = ActiveExperienceSelection(
          AppExperience.makeupArtist,
          brandId: 'brand-1',
        );
        expect(
          clientOnly.resolve(revokedLocal),
          const ActiveExperienceSelection(AppExperience.client),
        );
        expect(
          UserCapabilities.guest.resolve(revokedLocal),
          const ActiveExperienceSelection(AppExperience.guest),
        );
      },
    );

    testWidgets(
      'AT-22 deep-linking to /models/x as client shows RestrictedView',
      (tester) async {
        late GoRouter router;
        await tester.pumpWidget(
          _pumpRoutedApp(
            capabilities: clientOnly,
            initialLocation: AppRoutes.clientHome,
            onRouterReady: (r) => router = r,
          ),
        );
        await tester.pumpAndSettle();

        router.go('/models/model-99');
        await tester.pumpAndSettle();

        expect(find.text('وصول مقيّد'), findsOneWidget);
        expect(find.text('هذا الإجراء غير متاح لكِ'), findsOneWidget);
        expect(
          find.text(
            'ملفات الموديلز وفرص التعاون مخصصة للمهنيين المصرح لهم فقط، ولا يتم عرض أي بيانات للعميلات أو الزائرات.',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'deep-linking to /models/x as guest shows sign-in RestrictedView',
      (tester) async {
        late GoRouter router;
        await tester.pumpWidget(
          _pumpRoutedApp(
            capabilities: UserCapabilities.guest,
            initialLocation: AppRoutes.clientHome,
            onRouterReady: (r) => router = r,
          ),
        );
        await tester.pumpAndSettle();

        router.go('/models/model-99');
        await tester.pumpAndSettle();

        expect(find.text('سجّلي الدخول للمتابعة'), findsOneWidget);
        await tester.tap(find.text('تسجيل الدخول'));
        await tester.pumpAndSettle();
        expect(find.text('تسجيل الدخول برقم الهاتف'), findsOneWidget);
      },
    );

    testWidgets(
      'deep-linking to /models/x as trusted brand or model is allowed',
      (tester) async {
        late GoRouter router;
        await tester.pumpWidget(
          _pumpRoutedApp(
            capabilities: trustedCenterAndModel,
            initialLocation: AppRoutes.clientHome,
            onRouterReady: (r) => router = r,
          ),
        );
        await tester.pumpAndSettle();

        router.go('/models/model-99');
        await tester.pumpAndSettle();

        expect(find.text('وصول مقيّد'), findsNothing);
        expect(find.text('ملفي المهني'), findsOneWidget);
      },
    );
  });

  group('role shells & Android back navigation (AT-41)', () {
    testWidgets('renders all four role shells with exact 5 Arabic tabs', (
      tester,
    ) async {
      // 1. Client/Guest shell
      await tester.pumpWidget(
        _pumpRoutedApp(
          capabilities: UserCapabilities.guest,
          initialLocation: AppRoutes.clientHome,
        ),
      );
      await tester.pumpAndSettle();
      for (final label in ['اكتشفي', 'بحث', 'حجوزاتي', 'المحفوظات', 'حسابي']) {
        expect(find.text(label), findsOneWidget);
      }

      // 2. Makeup Artist shell
      late GoRouter muaRouter;
      await tester.pumpWidget(
        _pumpRoutedApp(
          key: const ValueKey('mua'),
          capabilities: untrustedMua,
          initialLocation: AppRoutes.clientHome,
          onRouterReady: (r) => muaRouter = r,
        ),
      );
      await tester.pumpAndSettle();
      muaRouter.go(AppRoutes.muaHome);
      await tester.pumpAndSettle();
      for (final label in [
        'نظرة عامة',
        'التقويم',
        'المعرض',
        'التعاونات',
        'المزيد',
      ]) {
        expect(find.text(label), findsAtLeastNWidgets(1));
      }

      // 3. Beauty Center shell
      late GoRouter centerRouter;
      await tester.pumpWidget(
        _pumpRoutedApp(
          key: const ValueKey('center'),
          capabilities: trustedCenterAndModel,
          initialLocation: AppRoutes.clientHome,
          onRouterReady: (r) => centerRouter = r,
        ),
      );
      await tester.pumpAndSettle();
      centerRouter.go(AppRoutes.centerHome);
      await tester.pumpAndSettle();
      for (final label in [
        'نظرة عامة',
        'التقويم',
        'الفروع',
        'التعاونات',
        'المزيد',
      ]) {
        expect(find.text(label), findsAtLeastNWidgets(1));
      }

      // 4. Model shell
      centerRouter.go(AppRoutes.modelOpportunities);
      await tester.pumpAndSettle();
      for (final label in ['الفرص', 'طلباتي', 'أعمالي', 'تعاوناتي', 'ملفي']) {
        expect(find.text(label), findsAtLeastNWidgets(1));
      }
    });

    testWidgets(
      'AT-41 Android back pops nested stack, then jumps to first tab, then exits',
      (tester) async {
        var exited = false;
        late GoRouter router;
        await tester.pumpWidget(
          _pumpRoutedApp(
            capabilities: clientOnly,
            initialLocation: AppRoutes.clientHome,
            onSystemExit: () => exited = true,
            onRouterReady: (r) => router = r,
          ),
        );
        await tester.pumpAndSettle();

        // Push a nested route inside tab 0
        router.go('/home/detail/42');
        await tester.pumpAndSettle();
        expect(find.text('تفاصيل الإطلالة'), findsOneWidget);

        // First back: pops nested route to tab 0 root
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.text('تفاصيل الإطلالة'), findsNothing);
        expect(find.bySemanticsLabel('بيوتي'), findsOneWidget);
        expect(exited, isFalse);

        // Switch to tab 1 (Explore)
        await tester.tap(find.text('بحث'));
        await tester.pumpAndSettle();

        // Second back: switches back to tab 0 (Home), does not exit
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(find.bySemanticsLabel('بيوتي'), findsOneWidget);
        expect(exited, isFalse);

        // Third back at tab 0 root: calls system exit
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
        expect(exited, isTrue);
      },
    );
  });

  group(
    'membership-based role switcher (AU-22, NS-02, G-01) & Account Hub (AU-10)',
    () {
      testWidgets(
        'client-only user never sees business or model shells in switcher',
        (tester) async {
          var addBrandTapped = false;
          var addModelTapped = false;
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                capabilitiesRepositoryProvider.overrideWithValue(
                  _FakeCapabilitiesRepo(clientOnly),
                ),
                localExperienceStoreProvider.overrideWithValue(
                  _MemoryExperienceStore(),
                ),
              ],
              child: MaterialApp(
                theme: AppTheme.light(),
                locale: const Locale('ar'),
                localizationsDelegates: appLocalizationDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                home: Scaffold(
                  body: SingleChildScrollView(
                    child: RoleSwitcherSheet(
                      onSelected: (_) {},
                      onAddBrand: () => addBrandTapped = true,
                      onAddModel: () => addModelTapped = true,
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(find.text('عميلة'), findsOneWidget);
          expect(find.text('خبيرة مكياج'), findsNothing);
          expect(find.text('بيوتي سنتر'), findsNothing);
          expect(find.text('موديل'), findsNothing);
          expect(find.text('إضافة دور مهني'), findsOneWidget);
          expect(
            find.text('إنشاء ملف براند (خبيرة مكياج أو بيوتي سنتر)'),
            findsOneWidget,
          );
          expect(find.text('التسجيل كموديل (للبالغين فقط)'), findsOneWidget);
          expect(addBrandTapped, isFalse);
          expect(addModelTapped, isFalse);
        },
      );

      testWidgets(
        'multi-capability user switches experience and persists selection locally',
        (tester) async {
          final store = _MemoryExperienceStore();
          ActiveExperienceSelection? selected;
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                capabilitiesRepositoryProvider.overrideWithValue(
                  _FakeCapabilitiesRepo(trustedCenterAndModel),
                ),
                localExperienceStoreProvider.overrideWithValue(store),
              ],
              child: MaterialApp(
                theme: AppTheme.light(),
                locale: const Locale('ar'),
                localizationsDelegates: appLocalizationDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                home: Builder(
                  builder: (context) => Scaffold(
                    body: ElevatedButton(
                      onPressed: () => RoleSwitcherSheet.show(
                        context,
                        onSelected: (s) => selected = s,
                        onAddBrand: () {},
                        onAddModel: () {},
                      ),
                      child: const Text('open'),
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          await tester.tap(find.text('open'));
          await tester.pumpAndSettle();

          expect(find.text('عميلة'), findsOneWidget);
          expect(find.text('بيوتي سنتر — ميزون ليالي'), findsOneWidget);
          expect(find.text('موديل'), findsOneWidget);
          expect(find.text('إضافة دور مهني'), findsNothing);

          await tester.tap(find.text('بيوتي سنتر — ميزون ليالي'));
          await tester.pumpAndSettle();

          expect(
            selected,
            const ActiveExperienceSelection(
              AppExperience.beautyCenter,
              brandId: 'brand-2',
            ),
          );
          expect(store.stored, selected);
        },
      );

      testWidgets(
        'Account hub excludes prototype-only rows and confirms sign out',
        (tester) async {
          final authRepo = _FakeAuthRepo(
            session: const AuthSessionSummary(
              userId: 'u1',
              phoneE164: '+201012345678',
            ),
          );
          final store = _MemoryExperienceStore()
            ..stored = const ActiveExperienceSelection(AppExperience.client);
          final draftStore = _MemoryBookingDraftStore();
          var signedOut = false;

          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                capabilitiesRepositoryProvider.overrideWithValue(
                  _FakeCapabilitiesRepo(clientOnly),
                ),
                localExperienceStoreProvider.overrideWithValue(store),
                bookingDraftStoreProvider.overrideWithValue(draftStore),
                attributionTokenStoreProvider.overrideWithValue(
                  AttributionTokenStore(storage: _MemoryAttributionKv()),
                ),
                authRepositoryProvider.overrideWithValue(authRepo),
                currentAuthSessionProvider.overrideWithValue(authRepo.session),
              ],
              child: MaterialApp(
                theme: AppTheme.light(),
                locale: const Locale('ar'),
                localizationsDelegates: appLocalizationDelegates,
                supportedLocales: AppLocalizations.supportedLocales,
                home: AccountHubScreen(
                  onSignIn: () {},
                  onExperienceSelected: (_) {},
                  onAddBrand: () {},
                  onAddModel: () {},
                  onSignedOut: () => signedOut = true,
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();

          // Prototype-only rows must not exist
          expect(find.textContaining('محاكاة'), findsNothing);
          expect(find.textContaining('فهرس'), findsNothing);
          expect(find.text('كتالوج المكوّنات'), findsNothing);

          // Masked phone & sign-out confirmation
          expect(find.textContaining('5678'), findsOneWidget);
          await tester.scrollUntilVisible(find.text('تسجيل الخروج'), 200);
          await tester.tap(find.text('تسجيل الخروج'));
          await tester.pumpAndSettle();
          expect(find.text('تسجيل الخروج؟'), findsOneWidget);

          await tester.tap(find.text('تسجيل الخروج').last);
          await tester.pumpAndSettle();
          expect(draftStore.clearCalls, 1);
          expect(authRepo.signOutCalls, 1);
          expect(store.stored, isNull);
          expect(signedOut, isTrue);
        },
      );
    },
  );
}
