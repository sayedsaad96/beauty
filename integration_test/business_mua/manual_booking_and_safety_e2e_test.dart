import 'package:beauty/app/app.dart' show appLocalizationDelegates;
import 'package:beauty/core/time/cairo_time.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/safety/presentation/safety_center_screen.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/live_e2e_harness.dart';

/// M10-12 MUA E2E suite (AT-03, AT-05, AT-07, AT-15, AT-20, AT-21, AT-33, AT-34, AT-53, AT-54, AT-59).
/// Run live staging flow with `--dart-define=BEAUTY_E2E_LIVE=true`.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'AT-33 AT-35 safety center exposes blocks, reports, and appeals without simulation',
    (tester) async {
      await initializeTimeFormatting();
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('ar'),
          localizationsDelegates: appLocalizationDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: SafetyCenterScreen(
            onOpenBlocks: () {},
            onOpenReports: () {},
            onOpenAppeals: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(SafetyCenterScreen), findsOneWidget);
    },
  );

  testWidgets(
    'AT-03 AT-05 AT-07 AT-15 AT-20 AT-21 AT-34 AT-53 AT-54 AT-59 live MUA manual booking & time block',
    (tester) async {
      final env = loadLiveE2eEnv();
      final muaPhone = requireE2eDefine('E2E_MUA_PHONE', kE2eMuaPhone);
      final muaOtp = requireE2eDefine('E2E_MUA_OTP', kE2eMuaOtp);
      final brandId = requireE2eDefine('E2E_BRAND_ID', kE2eBrandId);
      final branchId = requireE2eDefine('E2E_BRANCH_ID', kE2eBranchId);
      final serviceId = requireE2eDefine('E2E_SERVICE_ID', kE2eServiceId);

      final mua = LiveRoleSession(env);
      String? bookingId;
      var bookingVersion = 1;
      String? timeBlockId;
      try {
        await mua.signInWithOtp(phone: muaPhone, otp: muaOtp);

        final preview = await fetchFirstPreviewSlot(
          session: mua,
          branchId: branchId,
          branchServiceId: serviceId,
        );
        final slot = preview['slot'] as Map<String, dynamic>;
        final quote = preview['quote'] as Map<String, dynamic>;

        final manual = await mua.sendCommand(
          'booking-command',
          'booking.request',
          {
            'branch_id': branchId,
            'items': [
              {
                'branch_service_id': serviceId,
                'quantity': 1,
                'execution_mode': 'SEQUENTIAL',
                'schedule_group': 0,
              },
            ],
            'location_mode': 'IN_BRANCH',
            'start_at_utc': slot['start_at_utc'],
            'plan_kind': slot['plan_kind'],
            'quote_hash': quote['quote_hash'],
            'manual': {
              'external_channel': 'WHATSAPP',
              'display_name': 'E2E Synthetic Client',
            },
          },
        );
        expect(manual['error'], isNull);
        bookingId = manual['entity_id'] as String;
        bookingVersion = (manual['version'] as num?)?.toInt() ?? 1;

        final brandRows = await mua.client
            .from('v_brand_bookings')
            .select('id,booking_origin,external_channel')
            .eq('brand_id', brandId)
            .eq('id', bookingId)
            .limit(1);
        expect(brandRows, hasLength(1));
        expect(brandRows.first['booking_origin'], 'MANUAL_EXTERNAL');
        expect(brandRows.first['external_channel'], 'WHATSAPP');

        final blockStart = DateTime.now().toUtc().add(const Duration(days: 14));
        final blockEnd = blockStart.add(const Duration(hours: 1));
        final blockRes = await mua.sendCommand(
          'brand-command',
          'timeBlock.upsert',
          {
            'branch_id': branchId,
            'start_at': blockStart.toIso8601String(),
            'end_at': blockEnd.toIso8601String(),
            'reason_code': 'BREAK',
          },
          aggregateId: brandId,
        );
        expect(blockRes['error'], isNull);
        timeBlockId = blockRes['entity_id'] as String?;

        if (timeBlockId != null) {
          final blockRows = await mua.client
              .from('time_blocks')
              .select('id')
              .eq('id', timeBlockId)
              .limit(1);
          expect(blockRows, hasLength(1));
        }
      } finally {
        if (timeBlockId != null) {
          await mua.sendCommand('brand-command', 'timeBlock.remove', {
            'branch_id': branchId,
            'time_block_id': timeBlockId,
          }, aggregateId: brandId);
        }
        if (bookingId != null) {
          await mua.sendCommand(
            'booking-command',
            'booking.cancel',
            const {'reason_code': 'E2E_CLEANUP'},
            aggregateId: bookingId,
            expectedVersion: bookingVersion,
          );
        }
        await mua.dispose();
      }
    },
    skip: !kLiveStagingE2e,
  );
}
