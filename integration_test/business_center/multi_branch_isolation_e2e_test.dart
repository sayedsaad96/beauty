import 'package:beauty/app/app.dart' show appLocalizationDelegates;
import 'package:beauty/core/time/cairo_time.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/calendar/data/calendar_repository.dart';
import 'package:beauty/features/calendar/domain/calendar_models.dart';
import 'package:beauty/features/calendar/presentation/business_calendar_screen.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/live_e2e_harness.dart';

class _CenterCalendarRepo implements BusinessCalendarRepository {
  @override
  Future<BusinessCalendarData> fetchCalendar({
    required String brandId,
    required DateTime rangeStartUtc,
    required DateTime rangeEndUtc,
    String? branchId,
  }) async => BusinessCalendarData(
    brandId: brandId,
    branches: const [
      CalendarBranchOption(id: 'br-1', name: 'الزمالك'),
      CalendarBranchOption(id: 'br-2', name: 'المعادي'),
    ],
    resources: const [],
    events: [
      CalendarEventItem(
        id: 'ev-1',
        branchId: 'br-1',
        title: 'CENTER-1',
        source: CalendarEventSource.marketplace,
        startAtUtc: DateTime.utc(2026, 12, 24, 10),
        endAtUtc: DateTime.utc(2026, 12, 24, 12),
      ),
    ],
  );
}

/// M10-12 Beauty Center multi-branch E2E suite (AT-06, AT-10, AT-11, AT-22, AT-23, AT-32).
/// Run live staging isolation test with `--dart-define=BEAUTY_E2E_LIVE=true`.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'AT-06 AT-21 multi-branch center calendar displays branch switcher chips',
    (tester) async {
      await initializeTimeFormatting();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            businessCalendarRepositoryProvider.overrideWithValue(
              _CenterCalendarRepo(),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('ar'),
            localizationsDelegates: appLocalizationDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: BusinessCalendarScreen(
              brandId: 'brand-center',
              initialDate: DateTime.utc(2026, 12, 24),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('الزمالك'), findsOneWidget);
      expect(find.text('المعادي'), findsOneWidget);
    },
  );

  testWidgets(
    'AT-10 AT-11 AT-22 AT-23 AT-32 live multi-branch manager isolation on staging',
    (tester) async {
      final env = loadLiveE2eEnv();
      final ownerPhone = requireE2eDefine(
        'E2E_CENTER_OWNER_PHONE',
        kE2eCenterOwnerPhone,
      );
      final ownerOtp = requireE2eDefine(
        'E2E_CENTER_OWNER_OTP',
        kE2eCenterOwnerOtp,
      );
      final mgrPhone = requireE2eDefine(
        'E2E_CENTER_MANAGER_PHONE',
        kE2eCenterManagerPhone,
      );
      final mgrOtp = requireE2eDefine(
        'E2E_CENTER_MANAGER_OTP',
        kE2eCenterManagerOtp,
      );
      final brandId = requireE2eDefine('E2E_BRAND_ID', kE2eBrandId);
      final allowedBranchId = requireE2eDefine('E2E_BRANCH_ID', kE2eBranchId);
      final otherBranchId = requireE2eDefine(
        'E2E_OTHER_BRANCH_ID',
        kE2eOtherBranchId,
      );

      final owner = LiveRoleSession(env);
      final manager = LiveRoleSession(env);
      String? seededOtherBookingId;
      var seededOtherBookingVersion = 1;
      try {
        await owner.signInWithOtp(phone: ownerPhone, otp: ownerOtp);
        await manager.signInWithOtp(phone: mgrPhone, otp: mgrOtp);

        // Ensure a known booking exists in otherBranchId before asserting manager isolation.
        var ownerOtherRows = await owner.client
            .from('v_brand_bookings')
            .select('id,branch_id')
            .eq('brand_id', brandId)
            .eq('branch_id', otherBranchId)
            .limit(10);
        if (ownerOtherRows.isEmpty &&
            kE2eOtherBranchServiceId.trim().isNotEmpty) {
          final preview = await fetchFirstPreviewSlot(
            session: owner,
            branchId: otherBranchId,
            branchServiceId: kE2eOtherBranchServiceId.trim(),
          );
          final slot = preview['slot'] as Map<String, dynamic>;
          final quote = preview['quote'] as Map<String, dynamic>;
          final created = await owner.sendCommand(
            'booking-command',
            'booking.request',
            {
              'branch_id': otherBranchId,
              'items': [
                {
                  'branch_service_id': kE2eOtherBranchServiceId.trim(),
                  'quantity': 1,
                  'execution_mode': 'SEQUENTIAL',
                  'schedule_group': 0,
                },
              ],
              'location_mode': 'IN_BRANCH',
              'start_at_utc': slot['start_at_utc'],
              'plan_kind': slot['plan_kind'],
              'quote_hash': quote['quote_hash'],
            },
          );
          expect(created['error'], isNull);
          seededOtherBookingId = created['entity_id'] as String;
          seededOtherBookingVersion =
              (created['version'] as num?)?.toInt() ?? 1;
          ownerOtherRows = await owner.client
              .from('v_brand_bookings')
              .select('id,branch_id')
              .eq('brand_id', brandId)
              .eq('branch_id', otherBranchId)
              .limit(10);
        }
        expect(
          ownerOtherRows,
          isNotEmpty,
          reason: 'Owner must observe at least one booking in otherBranchId before asserting manager isolation.',
        );
        final knownOtherBookingId = ownerOtherRows.first['id'] as String;

        // Owner can query both branches including the known booking.
        final ownerBoth = await owner.client
            .from('v_brand_bookings')
            .select('id,branch_id')
            .eq('brand_id', brandId)
            .inFilter('branch_id', [allowedBranchId, otherBranchId])
            .limit(20);
        expect(ownerBoth.any((r) => r['id'] == knownOtherBookingId), isTrue);

        // Scoped branch manager must see zero rows for the other branch.
        final leaked = await manager.client
            .from('v_brand_bookings')
            .select('id')
            .eq('brand_id', brandId)
            .eq('branch_id', otherBranchId)
            .limit(10);
        expect(leaked, isEmpty);

        // Cross-branch mutation must be rejected with FORBIDDEN_SCOPE.
        final denied = await manager.sendCommand(
          'brand-command',
          'timeBlock.upsert',
          {
            'branch_id': otherBranchId,
            'start_at': DateTime.now()
                .toUtc()
                .add(const Duration(days: 15))
                .toIso8601String(),
            'end_at': DateTime.now()
                .toUtc()
                .add(const Duration(days: 15, hours: 1))
                .toIso8601String(),
            'reason_code': 'BREAK',
          },
          aggregateId: brandId,
        );
        final err = denied['error'] as Map<String, dynamic>?;
        expect(err?['code'], 'FORBIDDEN_SCOPE');
      } finally {
        if (seededOtherBookingId != null) {
          await owner.sendCommand(
            'booking-command',
            'booking.cancel',
            const {'reason_code': 'E2E_CLEANUP'},
            aggregateId: seededOtherBookingId,
            expectedVersion: seededOtherBookingVersion,
          );
        }
        await owner.dispose();
        await manager.dispose();
      }
    },
    skip: !kLiveStagingE2e,
  );
}
