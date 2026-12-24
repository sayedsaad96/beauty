import 'package:beauty/app/app.dart';
import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/client_bookings/data/client_bookings_repository.dart';
import 'package:beauty/features/client_bookings/domain/client_booking_models.dart';
import 'package:beauty/features/client_bookings/presentation/client_booking_detail_screen.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeClientBookingsRepo implements ClientBookingsRepository {
  _FakeClientBookingsRepo({required this.detail, this.failReschedule = false});

  final ClientBookingDetail detail;
  final bool failReschedule;
  String? lastDepositEvent;

  @override
  bool get isAuthenticated => true;

  @override
  Future<List<ClientBookingSummary>> fetchMyBookings() async => const [];

  @override
  Future<ClientBookingDetail?> fetchBookingDetail(String bookingId) async =>
      detail;

  @override
  Future<Result<String, CommandError>> sendDepositEvent({
    required String bookingId,
    required int expectedVersion,
    required String event,
    String? reference,
    required String intentId,
  }) async {
    lastDepositEvent = event;
    return const Result.success('MARKED_SENT');
  }

  @override
  Future<Result<String, CommandError>> reschedule({
    required String bookingId,
    required int expectedVersion,
    required String startAtUtc,
    required String intentId,
  }) async => failReschedule
      ? const Result.failure(
          CommandError(
            code: 'RESOURCE_CONFLICT',
            messageKey: 'RESOURCE_CONFLICT',
            retryable: false,
          ),
        )
      : const Result.success('CONFIRMED');

  @override
  Future<Result<String, CommandError>> cancel({
    required String bookingId,
    required int expectedVersion,
    required String intentId,
  }) async => const Result.success('CANCELLED_BY_CLIENT');

  @override
  Future<Result<String, CommandError>> acknowledgeCompletion({
    required String bookingId,
    required int expectedVersion,
    required String intentId,
  }) async => const Result.success('COMPLETED');

  @override
  Future<Result<String, CommandError>> reportDispute({
    required String bookingId,
    required int expectedVersion,
    required String reasonCode,
    required String intentId,
  }) async => const Result.success('DISPUTED');
}

void main() {
  test('AT-13 every canonical booking and deposit status has an Arabic explainer without bank claims', () {
    for (final status in allCanonicalBookingStatuses) {
      final text = bookingStatusExplainerAr(status);
      expect(text.trim(), isNotEmpty);
      expect(text, isNot(contains('بنك')));
    }
    for (final status in allCanonicalDepositStatuses) {
      final text = depositStatusExplainerAr(status);
      expect(text.trim(), isNotEmpty);
      expect(text, isNot(contains('بنك')));
    }
  });

  testWidgets(
    'AT-14 AT-16 sends MARKED_SENT deposit event and preserves original booking when reschedule fails',
    (tester) async {
      final repo = _FakeClientBookingsRepo(
        failReschedule: true,
        detail: ClientBookingDetail(
          id: 'bk-1',
          code: 'B-101',
          brandId: 'b-1',
          branchId: 'br-1',
          bookingStatus: 'AWAITING_DEPOSIT',
          depositStatus: 'INSTRUCTIONS_SHOWN',
          locationMode: 'IN_BRANCH',
          scheduledStartAt: DateTime.utc(2026, 12, 30, 10),
          scheduledEndAt: DateTime.utc(2026, 12, 30, 12),
          subtotalSnapshot: 3000,
          travelFeeSnapshot: 0,
          totalSnapshot: 3000,
          currency: 'EGP',
          version: 2,
          items: const [
            ClientBookingLineItem(
              id: 'i-1',
              name: 'مكياج عروس',
              quantity: 1,
              unitPriceSnapshot: 3000,
              durationSnapshot: 120,
            ),
          ],
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [clientBookingsRepositoryProvider.overrideWithValue(repo)],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('ar'),
            localizationsDelegates: appLocalizationDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const ClientBookingDetailScreen(bookingId: 'bk-1'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('أرسلت العربون'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'REF-99');
      await tester.tap(find.text('حفظ'));
      await tester.pumpAndSettle();
      expect(repo.lastDepositEvent, 'MARKED_SENT');

      final rescheduleBtn = find.text('إعادة جدولة');
      await tester.ensureVisible(rescheduleBtn);
      await tester.tap(rescheduleBtn);
      await tester.pumpAndSettle();
      expect(
        find.textContaining('يُحتفظ بالموعد الأصلي حتى تأكيد الجديد'),
        findsOneWidget,
      );
      await tester.tap(find.text('حفظ'));
      await tester.pumpAndSettle();
      expect(find.textContaining('تم الاحتفاظ بموعدك الأصلي'), findsOneWidget);
    },
  );
}
