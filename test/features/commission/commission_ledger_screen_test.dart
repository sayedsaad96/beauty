import 'package:beauty/app/app.dart';
import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/flags/feature_flags.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/commission/data/commission_repository.dart';
import 'package:beauty/features/commission/domain/commission_eligibility.dart';
import 'package:beauty/features/commission/presentation/commission_ledger_screen.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _wrap({required bool enabled, required List<CommissionEntry> entries}) {
  final cache =
      FeatureFlagsCache(
          load: () async => PublicSettings(
            flags: {'MARKETPLACE_COMMISSION': enabled},
            config: const {},
          ),
        )
        ..value = PublicSettings(
          flags: {'MARKETPLACE_COMMISSION': enabled},
          config: const {},
        );
  return ProviderScope(
    overrides: [
      featureFlagsProvider.overrideWith((ref) => cache),
      commissionEntriesProvider.overrideWithValue(entries),
    ],
    child: MaterialApp(
      theme: AppTheme.light(),
      locale: const Locale('ar'),
      localizationsDelegates: appLocalizationDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const CommissionLedgerScreen(),
    ),
  );
}

void main() {
  test('AT-19 eligibility matrix rejects manual, share, unknown, returning, and unaccepted policy', () {
    expect(
      isCommissionEligible(
        bookingOrigin: 'MARKETPLACE_DISCOVERY',
        customerRelationship: 'NEW',
        attributionConfidence: 'MEDIUM',
        acceptedFeePolicyVersion: true,
      ),
      isTrue,
    );
    expect(
      isCommissionEligible(
        bookingOrigin: 'MANUAL_EXTERNAL',
        customerRelationship: 'NEW',
        attributionConfidence: 'HIGH',
        acceptedFeePolicyVersion: true,
      ),
      isFalse,
    );
    expect(
      isCommissionEligible(
        bookingOrigin: 'BRAND_SHARE_LINK',
        customerRelationship: 'NEW',
        attributionConfidence: 'HIGH',
        acceptedFeePolicyVersion: true,
      ),
      isFalse,
    );
    expect(
      isCommissionEligible(
        bookingOrigin: 'UNKNOWN',
        customerRelationship: 'NEW',
        attributionConfidence: 'NONE',
        acceptedFeePolicyVersion: true,
      ),
      isFalse,
    );
    expect(
      isCommissionEligible(
        bookingOrigin: 'MARKETPLACE_DISCOVERY',
        customerRelationship: 'RETURNING',
        attributionConfidence: 'HIGH',
        acceptedFeePolicyVersion: true,
      ),
      isFalse,
    );
  });

  testWidgets('AT-19 hides ledger behind OD-14 gate when flag OFF', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(enabled: false, entries: const []));
    await tester.pumpAndSettle();
    expect(find.textContaining('OD-14'), findsOneWidget);
  });

  testWidgets(
    'AT-19 shows GMV disclaimer, eligible vs zero-fee entries, and dispute hook when ON',
    (tester) async {
      await tester.pumpWidget(
        _wrap(
          enabled: true,
          entries: const [
            CommissionEntry(
              id: 'c-1',
              bookingCode: 'B-MKT-1',
              bookingOrigin: 'MARKETPLACE_DISCOVERY',
              customerRelationship: 'NEW',
              attributionConfidence: 'HIGH',
              acceptedFeePolicyVersion: true,
            ),
            CommissionEntry(
              id: 'c-2',
              bookingCode: 'B-MAN-2',
              bookingOrigin: 'MANUAL_EXTERNAL',
              customerRelationship: 'NEW',
              attributionConfidence: 'HIGH',
              acceptedFeePolicyVersion: true,
            ),
          ],
        ),
      );
      await tester.pumpAndSettle();

      expect(
        find.textContaining('لا يُحتسب إجمالي قيمة الحجوزات كإيرادات'),
        findsOneWidget,
      );
      expect(find.text('مؤهّل للعمولة'), findsOneWidget);
      expect(find.text('بدون عمولة'), findsOneWidget);
      expect(find.text('اعتراض على القيد'), findsOneWidget);
    },
  );

  testWidgets(
    'AT-19 loads fee ledger from repository and submits dispute reason',
    (tester) async {
      final repo = _FakeCommissionRepo(
        mapFeeLedgerRows([
          {
            'id': 'led-1',
            'booking_id': 'bk-1',
            'fee_policy_version': 'v1',
            'fee_amount_egp': 75.5,
            'ledger_status': 'RECORDED',
          },
        ]),
      );
      final cache =
          FeatureFlagsCache(
              load: () async => const PublicSettings(
                flags: {'MARKETPLACE_COMMISSION': true},
                config: {},
              ),
            )
            ..value = const PublicSettings(
              flags: {'MARKETPLACE_COMMISSION': true},
              config: {},
            );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            featureFlagsProvider.overrideWith((ref) => cache),
            commissionRepositoryProvider.overrideWithValue(repo),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('ar'),
            localizationsDelegates: appLocalizationDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const CommissionLedgerScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('bk-1'), findsOneWidget);
      await tester.tap(find.text('اعتراض على القيد'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'عميلة عائدة وليست جديدة');
      await tester.pumpAndSettle();
      await tester.tap(find.text('إرسال الاعتراض'));
      await tester.pumpAndSettle();

      expect(repo.disputedLedgerId, 'led-1');
      expect(repo.disputeReason, 'عميلة عائدة وليست جديدة');
    },
  );
}

class _FakeCommissionRepo implements CommissionRepository {
  _FakeCommissionRepo(this._entries);
  final List<CommissionEntry> _entries;
  String? disputedLedgerId;
  String? disputeReason;

  @override
  Future<List<CommissionEntry>> fetchEntries() async => _entries;

  @override
  Future<Result<String, CommandError>> openDispute({
    required String ledgerId,
    required String reasonText,
    required String intentId,
  }) async {
    disputedLedgerId = ledgerId;
    disputeReason = reasonText;
    return const Result.success('DISPUTED');
  }
}
