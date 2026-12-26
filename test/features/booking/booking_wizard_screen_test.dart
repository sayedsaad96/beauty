import 'package:beauty/app/app.dart';
import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/links/attribution_token_store.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/core/time/cairo_time.dart';
import 'package:beauty/core/time/date_formatters.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/booking/data/booking_draft_store.dart';
import 'package:beauty/features/booking/data/booking_repository.dart';
import 'package:beauty/features/booking/domain/booking_models.dart';
import 'package:beauty/features/booking/presentation/booking_wizard_screen.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

class _InMemoryAttributionKv implements AttributionKeyValue {
  final Map<String, String> values = {};

  @override
  Future<void> delete(String key) async => values.remove(key);

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;
}

class _InMemoryDraftStore implements BookingDraftStore {
  BookingDraft? draft;

  @override
  Future<void> clear() async => draft = null;

  @override
  Future<BookingDraft?> readForResume({
    required String? resumeToken,
    required String? currentUserId,
    DateTime? now,
  }) async {
    final d = draft;
    if (d == null || resumeToken == null || d.resumeToken != resumeToken) {
      return null;
    }
    if (d.claimedByUserId != null && d.claimedByUserId != currentUserId) {
      draft = null;
      return null;
    }
    return d;
  }

  @override
  Future<void> save(BookingDraft value) async => draft = value;
}

class _FakeBookingRepo implements BookingRepository {
  _FakeBookingRepo({
    required this.isAuthenticated,
    this.currentUserId,
    this.previewTotal = 3500,
    this.slotStartAtUtc = '2026-12-30T10:00:00Z',
    this.slotEndAtUtc = '2026-12-30T12:00:00Z',
    this.slotPlanKind = 'REQUESTED',
    this.slotItems = const [],
  });

  @override
  final bool isAuthenticated;
  @override
  final String? currentUserId;
  num previewTotal;
  static const String quoteHash =
      '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef';
  String slotStartAtUtc;
  String slotEndAtUtc;
  String slotPlanKind;
  List<BookingSlotItem> slotItems;
  final List<String> submitIntentIds = [];
  List<BookingSelectedItem>? lastPreviewItems;
  String? lastPreviewAttribution;
  Map<String, dynamic>? lastPayload;

  @override
  Future<BookingCatalogData> fetchCatalog(String brandId) async =>
      const BookingCatalogData(
        brandId: 'b-1',
        brandName: 'سارة للجمال',
        branches: [
          BookingBranchOption(
            id: 'br-1',
            name: 'الزمالك',
            timezone: 'Africa/Cairo',
            acceptsHomeService: true,
            coverageAreas: [
              BookingCoverageOption(
                areaId: 'a-1',
                areaName: 'المعادي',
                travelFeeAmount: 200,
                travelBufferMin: 30,
              ),
            ],
          ),
        ],
        services: [
          BookingServiceOption(
            branchServiceId: 'bs-1',
            branchId: 'br-1',
            name: 'مكياج عروس',
            priceAmount: 3500,
            durationMin: 120,
            locationModes: ['IN_BRANCH', 'CLIENT_HOME'],
            requiresApproval: true,
            depositMode: 'FIXED',
            depositValue: 500,
            maxQuantity: 3,
          ),
          BookingServiceOption(
            branchServiceId: 'bs-2',
            branchId: 'br-1',
            name: 'تصفيف شعر',
            priceAmount: 1500,
            durationMin: 90,
            locationModes: ['IN_BRANCH', 'CLIENT_HOME'],
            requiresApproval: true,
            depositMode: 'NONE',
            depositValue: 0,
            maxQuantity: 2,
          ),
        ],
      );

  @override
  Future<Result<BookingPreviewResult, CommandError>> preview({
    required String branchId,
    required String dateIso,
    required String locationMode,
    String? clientAreaId,
    required List<BookingSelectedItem> items,
    String? attributionToken,
    required String intentId,
  }) async {
    lastPreviewItems = List<BookingSelectedItem>.of(items);
    lastPreviewAttribution = attributionToken;
    return Result.success(
      BookingPreviewResult(
        branchTimezone: 'Africa/Cairo',
        slots: [
          BookingPreviewSlot(
            startAtUtc: slotStartAtUtc,
            endAtUtc: slotEndAtUtc,
            planKind: slotPlanKind,
            items: slotItems,
          ),
        ],
        quote: BookingPreviewQuote(
          quoteHash: quoteHash,
          currency: 'EGP',
          subtotal: previewTotal,
          travelFee: 0,
          total: previewTotal,
          depositTotal: 500,
          requiresApproval: true,
        ),
      ),
    );
  }

  @override
  Future<Result<BookingSubmitResult, CommandError>> submitBooking({
    required String branchId,
    required List<BookingSelectedItem> items,
    required String locationMode,
    String? clientAreaId,
    required String startAtUtc,
    required String planKind,
    required String quoteHash,
    String? addressText,
    String? addressNotes,
    String? attributionToken,
    String? rebookSourceType,
    String? rebookSourceId,
    required String intentId,
  }) async {
    submitIntentIds.add(intentId);
    lastPayload = {
      'branch_id': branchId,
      'items': items.map((e) => e.toPayloadJson()).toList(),
      'location_mode': locationMode,
      'start_at_utc': startAtUtc,
      'plan_kind': planKind,
      'quote_hash': quoteHash,
      'address_text': addressText,
      'address_notes': addressNotes,
      'attribution_token': attributionToken,
      'rebook_source_type': rebookSourceType,
      'rebook_source_id': rebookSourceId,
    };
    return const Result.success(
      BookingSubmitResult(bookingId: 'bk-1', bookingStatus: 'REQUESTED'),
    );
  }
}

Widget _wrap({
  Key? key,
  required _FakeBookingRepo repo,
  required _InMemoryDraftStore store,
  String? initialServiceId = 'bs-1',
  String? rebookSourceType,
  String? rebookSourceId,
  String? attributionToken,
  String? resumeToken,
  ValueChanged<String>? onRequireSignIn,
  DateTime Function()? clock,
}) => ProviderScope(
  key: key,
  overrides: [
    bookingRepositoryProvider.overrideWithValue(repo),
    bookingDraftStoreProvider.overrideWithValue(store),
    attributionTokenStoreProvider.overrideWithValue(
      AttributionTokenStore(storage: _InMemoryAttributionKv()),
    ),
  ],
  child: MaterialApp(
    theme: AppTheme.light(),
    locale: const Locale('ar'),
    localizationsDelegates: appLocalizationDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: BookingWizardScreen(
      brandId: 'b-1',
      initialBranchId: 'br-1',
      initialServiceId: initialServiceId,
      rebookSourceType: rebookSourceType,
      rebookSourceId: rebookSourceId,
      attributionToken: attributionToken,
      resumeToken: resumeToken,
      onRequireSignIn: onRequireSignIn,
      clock: clock,
    ),
  ),
);

void main() {
  setUpAll(initializeTimeFormatting);

  test('buildSelectedBookingItems assigns shared scheduleGroup 0 for both PARALLEL and SEQUENTIAL modes', () {
    final parallel = buildSelectedBookingItems(
      quantities: const {'bs-1': 1, 'bs-2': 2, 'bs-zero': 0},
      executionMode: 'PARALLEL',
    );
    expect(parallel.length, 2);
    expect(parallel.every((i) => i.scheduleGroup == 0), isTrue);
    expect(parallel.every((i) => i.executionMode == 'PARALLEL'), isTrue);

    final sequential = buildSelectedBookingItems(
      quantities: const {'bs-1': 1, 'bs-2': 1},
      executionMode: 'SEQUENTIAL',
    );
    expect(sequential.length, 2);
    expect(sequential.every((i) => i.scheduleGroup == 0), isTrue);
    expect(sequential.every((i) => i.executionMode == 'SEQUENTIAL'), isTrue);
  });

  testWidgets(
    'AT-09 AT-12 parallel mode shares scheduleGroup 0, formats branch time in Arabic, and guest saves resume token',
    (tester) async {
      final slotStart = '2026-12-30T22:30:00Z';
      final slotEnd = '2026-12-30T23:30:00Z';
      final repo = _FakeBookingRepo(
        isAuthenticated: false,
        slotStartAtUtc: slotStart,
        slotEndAtUtc: slotEnd,
        slotPlanKind: 'SEQUENTIAL_ALTERNATIVE',
        slotItems: [
          BookingSlotItem(
            itemIndex: 0,
            quantityIndex: 0,
            branchServiceId: 'bs-1',
            startAt: slotStart,
            endAt: '2026-12-30T23:00:00Z',
          ),
          BookingSlotItem(
            itemIndex: 1,
            quantityIndex: 0,
            branchServiceId: 'bs-2',
            startAt: '2026-12-30T23:00:00Z',
            endAt: slotEnd,
          ),
        ],
      );
      final store = _InMemoryDraftStore();
      String? signInTarget;
      await tester.pumpWidget(
        _wrap(
          repo: repo,
          store: store,
          onRequireSignIn: (t) => signInTarget = t,
        ),
      );
      await tester.pumpAndSettle();

      // Select a second distinct service so both run in parallel group 0.
      await tester.tap(find.byIcon(LucideIcons.plus).at(1));
      await tester.pumpAndSettle();
      await tester.tap(find.text('التالي'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('عرض الأوقات المتاحة'));
      await tester.pumpAndSettle();

      expect(repo.lastPreviewItems!.length, 2);
      expect(repo.lastPreviewItems!.every((e) => e.scheduleGroup == 0), isTrue);
      expect(
        repo.lastPreviewItems!.every((e) => e.executionMode == 'PARALLEL'),
        isTrue,
      );

      final expectedLabel = formatBranchSlotRange(
        startUtc: DateTime.parse(slotStart).toUtc(),
        endUtc: DateTime.parse(slotEnd).toUtc(),
        timeZone: 'Africa/Cairo',
      );
      expect(find.text(expectedLabel), findsOneWidget);
      expect(find.textContaining('T22:30:00Z'), findsNothing);

      await tester.tap(find.text(expectedLabel));
      await tester.pumpAndSettle();
      expect(find.textContaining('متتابعة'), findsOneWidget);

      await tester.tap(find.byType(CheckboxListTile));
      await tester.pumpAndSettle();
      await tester.tap(find.text('التالي'));
      await tester.pumpAndSettle();

      expect(find.text('الدفع يتم خارج التطبيق'), findsOneWidget);
      await tester.tap(find.text('تأكيد طلب الحجز').last);
      await tester.pumpAndSettle();

      expect(signInTarget, isNotNull);
      expect(signInTarget, startsWith('/book/b-1?resumeToken='));
      expect(store.draft, isNotNull);
      expect(signInTarget, '/book/b-1?resumeToken=${store.draft!.resumeToken}');
    },
  );

  testWidgets(
    'AT-01 guest sequential draft preserves items, mode, planKind, attribution, rebook source, and UTC submission after login',
    (tester) async {
      final guestRepo = _FakeBookingRepo(
        isAuthenticated: false,
        slotStartAtUtc: '2026-12-30T22:30:00Z',
        slotEndAtUtc: '2026-12-31T00:30:00Z',
        slotPlanKind: 'REQUESTED',
      );
      final store = _InMemoryDraftStore();
      String? signInTarget;

      await tester.pumpWidget(
        _wrap(
          key: const ValueKey('guest'),
          repo: guestRepo,
          store: store,
          rebookSourceType: 'BOOKING',
          rebookSourceId: 'old-bk-1',
          attributionToken: 'tok-123',
          onRequireSignIn: (t) => signInTarget = t,
        ),
      );
      await tester.pumpAndSettle();

      // Add second service and explicitly pick SEQUENTIAL mode.
      await tester.tap(find.byIcon(LucideIcons.plus).at(1));
      await tester.pumpAndSettle();
      await tester.tap(find.text('التالي'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('متتابع'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('عرض الأوقات المتاحة'));
      await tester.pumpAndSettle();

      final expectedLabel = formatBranchSlotRange(
        startUtc: DateTime.utc(2026, 12, 30, 22, 30),
        endUtc: DateTime.utc(2026, 12, 31, 0, 30),
        timeZone: 'Africa/Cairo',
      );
      await tester.tap(find.text(expectedLabel));
      await tester.pumpAndSettle();
      await tester.tap(find.text('التالي'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('تأكيد طلب الحجز').last);
      await tester.pumpAndSettle();

      final resumeToken = Uri.parse(signInTarget!)
          .queryParameters['resumeToken'];
      final savedIntentId = store.draft!.intentId;

      final authedRepo = _FakeBookingRepo(
        isAuthenticated: true,
        currentUserId: 'user-1',
        slotStartAtUtc: '2026-12-30T22:30:00Z',
        slotEndAtUtc: '2026-12-31T00:30:00Z',
        slotPlanKind: 'REQUESTED',
      );
      await tester.pumpWidget(
        _wrap(
          key: const ValueKey('authed'),
          repo: authedRepo,
          store: store,
          initialServiceId: null,
          resumeToken: resumeToken,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('تأكيد طلب الحجز').last);
      await tester.pumpAndSettle();

      expect(authedRepo.submitIntentIds, [savedIntentId]);
      expect(authedRepo.lastPreviewAttribution, 'tok-123');
      expect(authedRepo.lastPayload!['start_at_utc'], '2026-12-30T22:30:00Z');
      expect(authedRepo.lastPayload!['plan_kind'], 'REQUESTED');
      expect(authedRepo.lastPayload!['attribution_token'], 'tok-123');
      expect(authedRepo.lastPayload!['rebook_source_type'], 'BOOKING');
      expect(authedRepo.lastPayload!['rebook_source_id'], 'old-bk-1');
      expect(authedRepo.lastPayload!['address_notes'], isNull);
      expect(authedRepo.lastPayload!.containsKey('origin'), isFalse);

      final items = authedRepo.lastPayload!['items'] as List<dynamic>;
      expect(items.length, 2);
      expect(
        items.every(
          (i) => (i as Map<String, dynamic>)['execution_mode'] == 'SEQUENTIAL',
        ),
        isTrue,
      );
      expect(
        items.every((i) => (i as Map<String, dynamic>)['schedule_group'] == 0),
        isTrue,
      );
    },
  );

  testWidgets(
    'AT-01 restored draft flags price change and rejects silent slot planKind/end mismatch',
    (tester) async {
      final repo = _FakeBookingRepo(
        isAuthenticated: true,
        currentUserId: 'user-1',
        previewTotal: 4000,
      );
      final store = _InMemoryDraftStore()
        ..draft = BookingDraft(
          intentId: 'draft-intent-7',
          resumeToken: 'resume-7',
          expiresAt: DateTime.utc(2026, 12, 24, 15),
          brandId: 'b-1',
          branchId: 'br-1',
          items: const [
            BookingSelectedItem(branchServiceId: 'bs-1', quantity: 1),
          ],
          locationMode: 'IN_BRANCH',
          dateIso: '2026-12-30',
          selectedSlot: const BookingPreviewSlot(
            startAtUtc: '2026-12-30T10:00:00Z',
            endAtUtc: '2026-12-30T12:00:00Z',
            planKind: 'REQUESTED',
            items: [],
          ),
          quoteHash: '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
          expectedTotal: 3500,
        );
      await tester.pumpWidget(
        _wrap(
          key: const ValueKey('price-change'),
          repo: repo,
          store: store,
          resumeToken: 'resume-7',
          clock: () => DateTime.utc(2026, 12, 24, 14),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text(
          'تغيّر السعر منذ اختيارك الموعد. راجعي السعر الجديد للمتابعة.',
        ),
        findsOneWidget,
      );
      await tester.tap(find.text('قبول السعر الجديد'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('تأكيد طلب الحجز').last);
      await tester.pumpAndSettle();

      expect(repo.submitIntentIds, ['draft-intent-7']);
      expect(repo.lastPayload!.containsKey('origin'), isFalse);
      expect(find.text('تم إرسال طلب الحجز بنجاح'), findsWidgets);

      // Now verify planKind change forces re-selection on step 2.
      final mismatchRepo = _FakeBookingRepo(
        isAuthenticated: true,
        currentUserId: 'user-1',
        slotPlanKind: 'SEQUENTIAL_ALTERNATIVE',
      );
      final mismatchStore = _InMemoryDraftStore()
        ..draft = BookingDraft(
          intentId: 'draft-intent-8',
          resumeToken: 'resume-8',
          expiresAt: DateTime.utc(2026, 12, 24, 15),
          brandId: 'b-1',
          branchId: 'br-1',
          items: const [
            BookingSelectedItem(branchServiceId: 'bs-1', quantity: 1),
          ],
          locationMode: 'IN_BRANCH',
          dateIso: '2026-12-30',
          selectedSlot: const BookingPreviewSlot(
            startAtUtc: '2026-12-30T10:00:00Z',
            endAtUtc: '2026-12-30T12:00:00Z',
            planKind: 'REQUESTED',
            items: [],
          ),
          quoteHash: '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
          expectedTotal: 3500,
        );
      await tester.pumpWidget(
        _wrap(
          key: const ValueKey('plan-mismatch'),
          repo: mismatchRepo,
          store: mismatchStore,
          resumeToken: 'resume-8',
          clock: () => DateTime.utc(2026, 12, 24, 14),
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.text('الموعد المختار لم يعد متاحاً. اختاري وقتاً بديلاً.'),
        findsOneWidget,
      );
    },
  );

  test('AT-17 branch slot formatter handles near-midnight and Cairo DST transitions in Arabic', () {
    // Near midnight crosses Dec 30 UTC -> Dec 31 Cairo.
    final midnight = formatBranchSlotRange(
      startUtc: DateTime.utc(2026, 12, 30, 22, 30),
      endUtc: DateTime.utc(2026, 12, 30, 23, 30),
      timeZone: 'Africa/Cairo',
    );
    expect(midnight, isNot(contains('T22:30')));
    expect(midnight, contains('٣١'));

    // Spring forward: 21:30 UTC (23:30 EET) -> 22:30 UTC (01:30 EEST next day).
    final spring = formatBranchSlotRange(
      startUtc: DateTime.utc(2026, 4, 23, 21, 30),
      endUtc: DateTime.utc(2026, 4, 23, 22, 30),
      timeZone: 'Africa/Cairo',
    );
    expect(spring, contains('١١:٣٠'));
    expect(spring, contains('١:٣٠'));
    expect(spring, contains('٢٤'));

    // Fall back: 20:30 UTC (23:30 EEST) -> 21:30 UTC (23:30 EET).
    final fall = formatBranchSlotRange(
      startUtc: DateTime.utc(2026, 10, 29, 20, 30),
      endUtc: DateTime.utc(2026, 10, 29, 21, 30),
      timeZone: 'Africa/Cairo',
    );
    expect(fall, contains('١١:٣٠'));
  });

  test('policyInstructionsById resolves exact policy and hides wrong/missing instructions', () {
    const catalog = BookingCatalogData(
      brandId: 'b-1',
      brandName: 'Brand',
      branches: [],
      services: [],
      policyText: 'legacy-should-not-leak',
      policyInstructionsById: {
        'pol-a': 'تعليمات السياسة أ',
        'pol-b': 'تعليمات السياسة ب',
      },
    );
    expect(catalog.depositInstructionsForPolicy('pol-a'), 'تعليمات السياسة أ');
    expect(catalog.depositInstructionsForPolicy('pol-b'), 'تعليمات السياسة ب');
    expect(catalog.depositInstructionsForPolicy('pol-unknown'), isNull);
    expect(catalog.depositInstructionsForPolicy(null), isNull);
  });

  testWidgets(
    'booking review hides instructions when deposit is 0 or requires approval, and shows success even if draft store throws',
    (tester) async {
      final failingStore = _ThrowingDraftStore();
      final repo = _PolicyBookingRepo(
        isAuthenticated: true,
        currentUserId: 'user-1',
        depositTotal: 500,
        requiresApproval: true,
        policyId: 'pol-a',
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            bookingRepositoryProvider.overrideWithValue(repo),
            bookingDraftStoreProvider.overrideWithValue(failingStore),
            attributionTokenStoreProvider.overrideWithValue(
              AttributionTokenStore(storage: _InMemoryAttributionKv()),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('ar'),
            localizationsDelegates: appLocalizationDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const BookingWizardScreen(
              brandId: 'b-1',
              initialBranchId: 'br-1',
              initialServiceId: 'bs-1',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('التالي'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('عرض الأوقات المتاحة'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(AppCard).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('التالي'));
      await tester.pumpAndSettle();

      // Approval-required booking hides transfer instructions until approved.
      expect(find.text('تعليمات السياسة أ'), findsNothing);
      expect(
        find.text(
          'تظهر تعليمات تحويل العربون بعد موافقة العلامة على طلب الحجز.',
        ),
        findsOneWidget,
      );

      // Submit succeeds immediately even when draft store clear() throws.
      await tester.tap(find.text('تأكيد طلب الحجز').last);
      await tester.pumpAndSettle();
      expect(find.text('تم إرسال طلب الحجز بنجاح'), findsWidgets);
      expect(find.textContaining('bk-ok-99'), findsOneWidget);
      expect(repo.submitCount, 1);

      // Zero-deposit booking hides policy instructions completely.
      final zeroRepo = _PolicyBookingRepo(
        isAuthenticated: true,
        currentUserId: 'user-1',
        depositTotal: 0,
        requiresApproval: false,
        policyId: 'pol-b',
      );
      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('zero-dep'),
          overrides: [
            bookingRepositoryProvider.overrideWithValue(zeroRepo),
            bookingDraftStoreProvider.overrideWithValue(failingStore),
            attributionTokenStoreProvider.overrideWithValue(
              AttributionTokenStore(storage: _InMemoryAttributionKv()),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('ar'),
            localizationsDelegates: appLocalizationDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const BookingWizardScreen(
              brandId: 'b-1',
              initialBranchId: 'br-1',
              initialServiceId: 'bs-1',
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('التالي'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('عرض الأوقات المتاحة'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(AppCard).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('التالي'));
      await tester.pumpAndSettle();

      expect(find.text('تعليمات السياسة أ'), findsNothing);
      expect(find.text('تعليمات السياسة ب'), findsNothing);

      // Instant booking with policy A shows policy A text; policy B shows policy B text.
      for (final (polId, expectedText, otherText) in [
        ('pol-a', 'تعليمات السياسة أ', 'تعليمات السياسة ب'),
        ('pol-b', 'تعليمات السياسة ب', 'تعليمات السياسة أ'),
      ]) {
        final polRepo = _PolicyBookingRepo(
          isAuthenticated: true,
          currentUserId: 'user-1',
          depositTotal: 500,
          requiresApproval: false,
          policyId: polId,
        );
        await tester.pumpWidget(
          ProviderScope(
            key: ValueKey('instant-$polId'),
            overrides: [
              bookingRepositoryProvider.overrideWithValue(polRepo),
              bookingDraftStoreProvider.overrideWithValue(failingStore),
              attributionTokenStoreProvider.overrideWithValue(
                AttributionTokenStore(storage: _InMemoryAttributionKv()),
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.light(),
              locale: const Locale('ar'),
              localizationsDelegates: appLocalizationDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              home: const BookingWizardScreen(
                brandId: 'b-1',
                initialBranchId: 'br-1',
                initialServiceId: 'bs-1',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('التالي'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('عرض الأوقات المتاحة'));
        await tester.pumpAndSettle();
        await tester.tap(find.byType(AppCard).first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('التالي'));
        await tester.pumpAndSettle();

        expect(find.text(expectedText), findsOneWidget);
        expect(find.text(otherText), findsNothing);
      }

      // Guest sign-in still navigates even when draftStore.save() throws.
      String? signInTarget;
      final guestRepo = _PolicyBookingRepo(
        isAuthenticated: false,
        depositTotal: 500,
        requiresApproval: false,
        policyId: 'pol-a',
      );
      await tester.pumpWidget(
        ProviderScope(
          key: const ValueKey('guest-save-fail'),
          overrides: [
            bookingRepositoryProvider.overrideWithValue(guestRepo),
            bookingDraftStoreProvider.overrideWithValue(failingStore),
            attributionTokenStoreProvider.overrideWithValue(
              AttributionTokenStore(storage: _InMemoryAttributionKv()),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('ar'),
            localizationsDelegates: appLocalizationDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: BookingWizardScreen(
              brandId: 'b-1',
              initialBranchId: 'br-1',
              initialServiceId: 'bs-1',
              onRequireSignIn: (t) => signInTarget = t,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('التالي'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('عرض الأوقات المتاحة'));
      await tester.pumpAndSettle();
      await tester.tap(find.byType(AppCard).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('التالي'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('تأكيد طلب الحجز').last);
      await tester.pumpAndSettle();
      expect(signInTarget, startsWith('/book/b-1?resumeToken='));
    },
  );
}

class _ThrowingDraftStore implements BookingDraftStore {
  @override
  Future<void> clear() async => throw StateError('disk clear failed');

  @override
  Future<BookingDraft?> readForResume({
    required String? resumeToken,
    required String? currentUserId,
    DateTime? now,
  }) async => throw StateError('disk read failed');

  @override
  Future<void> save(BookingDraft draft) async =>
      throw StateError('disk save failed');
}

class _PolicyBookingRepo extends _FakeBookingRepo {
  _PolicyBookingRepo({
    required super.isAuthenticated,
    super.currentUserId,
    required this.depositTotal,
    required this.requiresApproval,
    required this.policyId,
  });

  final num depositTotal;
  final bool requiresApproval;
  final String policyId;
  int submitCount = 0;

  @override
  Future<BookingCatalogData> fetchCatalog(String brandId) async =>
      const BookingCatalogData(
        brandId: 'b-1',
        brandName: 'Brand',
        branches: [
          BookingBranchOption(
            id: 'br-1',
            name: 'الزمالك',
            timezone: 'Africa/Cairo',
            acceptsHomeService: false,
          ),
        ],
        services: [
          BookingServiceOption(
            branchServiceId: 'bs-1',
            branchId: 'br-1',
            name: 'خدمة 1',
            priceAmount: 1000,
            durationMin: 60,
            locationModes: ['IN_BRANCH'],
            requiresApproval: true,
            depositMode: 'FIXED',
            depositValue: 500,
            maxQuantity: 1,
            policyId: 'pol-a',
          ),
        ],
        policyInstructionsById: {
          'pol-a': 'تعليمات السياسة أ',
          'pol-b': 'تعليمات السياسة ب',
        },
      );

  @override
  Future<Result<BookingPreviewResult, CommandError>> preview({
    required String branchId,
    required String dateIso,
    required String locationMode,
    String? clientAreaId,
    required List<BookingSelectedItem> items,
    String? attributionToken,
    required String intentId,
  }) async => Result.success(
    BookingPreviewResult(
      branchTimezone: 'Africa/Cairo',
      slots: const [
        BookingPreviewSlot(
          startAtUtc: '2026-12-30T10:00:00Z',
          endAtUtc: '2026-12-30T11:00:00Z',
          planKind: 'REQUESTED',
          items: [],
        ),
      ],
      quote: BookingPreviewQuote(
        quoteHash: _FakeBookingRepo.quoteHash,
        currency: 'EGP',
        subtotal: 1000,
        travelFee: 0,
        total: 1000,
        depositTotal: depositTotal,
        requiresApproval: requiresApproval,
        policyId: policyId,
        policyVersion: 1,
      ),
    ),
  );

  @override
  Future<Result<BookingSubmitResult, CommandError>> submitBooking({
    required String branchId,
    required List<BookingSelectedItem> items,
    required String locationMode,
    String? clientAreaId,
    required String startAtUtc,
    required String planKind,
    required String quoteHash,
    String? addressText,
    String? addressNotes,
    String? attributionToken,
    String? rebookSourceType,
    String? rebookSourceId,
    required String intentId,
  }) async {
    submitCount++;
    return const Result.success(
      BookingSubmitResult(bookingId: 'bk-ok-99', bookingStatus: 'REQUESTED'),
    );
  }
}
