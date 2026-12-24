import 'package:beauty/app/app.dart';
import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/manual_booking/data/manual_booking_repository.dart';
import 'package:beauty/features/manual_booking/domain/manual_booking_models.dart';
import 'package:beauty/features/manual_booking/presentation/manual_booking_screen.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeManualBookingRepo implements ManualBookingRepository {
  _FakeManualBookingRepo({required this.canVerifyDeposit});

  final bool canVerifyDeposit;
  bool? lastDepositVerified;
  String? lastChannel;

  @override
  Future<ManualBookingSetupData> fetchSetup(String brandId) async =>
      ManualBookingSetupData(
        brandId: brandId,
        branches: const [ManualBookingBranch(id: 'br-1', name: 'الزمالك')],
        services: const [
          ManualBookingService(
            branchServiceId: 'bs-1',
            branchId: 'br-1',
            name: 'مكياج سواريه',
          ),
        ],
        customers: const [],
        canVerifyDeposit: canVerifyDeposit,
      );

  @override
  Future<Result<({List<String> slotStarts, String quoteHash}), CommandError>>
  previewSlot({
    required String branchId,
    required String branchServiceId,
    required int quantity,
    required String dateIso,
    required String intentId,
  }) async => const Result.success((
    slotStarts: ['2026-12-30T14:00:00Z'],
    quoteHash:
        '0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef',
  ));

  @override
  Future<Result<ManualBookingCreated, CommandError>> createManualBooking({
    required String branchId,
    required String branchServiceId,
    required int quantity,
    required String startAtUtc,
    required String quoteHash,
    required String externalChannel,
    String? customerId,
    String? displayName,
    String? phoneE164,
    required bool depositVerified,
    required String intentId,
  }) async {
    lastChannel = externalChannel;
    lastDepositVerified = depositVerified;
    return const Result.success(
      ManualBookingCreated(bookingId: 'bk-m1', state: 'CONFIRMED'),
    );
  }
}

void main() {
  testWidgets(
    'AT-15 AT-18 creator without DEPOSITS_VERIFY cannot mark deposit verified and sees non-commission notice',
    (tester) async {
      final repo = _FakeManualBookingRepo(canVerifyDeposit: false);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [manualBookingRepositoryProvider.overrideWithValue(repo)],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('ar'),
            localizationsDelegates: appLocalizationDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const ManualBookingScreen(brandId: 'brand-1'),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(SwitchListTile), findsNothing);
      await tester.enterText(find.byType(TextField).first, 'منى أحمد');
      await tester.tap(find.text('عرض الأوقات المتاحة'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('حفظ الحجز الخارجي'));
      await tester.pumpAndSettle();

      expect(repo.lastChannel, 'WHATSAPP');
      expect(repo.lastDepositVerified, isFalse);
      expect(
        find.textContaining('لا ينشئ حساب عميلة أو تقييماً أو عمولة'),
        findsOneWidget,
      );
    },
  );
}
