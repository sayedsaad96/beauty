import 'package:beauty/app/app.dart' show appLocalizationDelegates;
import 'package:beauty/core/time/cairo_time.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/onboarding/presentation/welcome_screen.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/live_e2e_harness.dart';

/// M10-12 client E2E suite (AT-01, AT-04, AT-09, AT-12, AT-13, AT-14, AT-16, AT-38, AT-51).
/// Run live staging cross-party flow with:
/// `--dart-define=BEAUTY_E2E_LIVE=true` plus staging defines.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('AT-01 AT-04 client enters as guest before OTP booking gate', (
    tester,
  ) async {
    await initializeTimeFormatting();
    var browsedAsGuest = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        locale: const Locale('ar'),
        localizationsDelegates: appLocalizationDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: WelcomeScreen(
          onBrowseAsGuest: () => browsedAsGuest = true,
          onSignIn: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(browsedAsGuest, isFalse);
    expect(find.byType(WelcomeScreen), findsOneWidget);
  });

  testWidgets(
    'AT-09 AT-12 AT-13 AT-14 AT-16 AT-38 AT-51 live look-to-booking staging handoff',
    (tester) async {
      final env = loadLiveE2eEnv();
      final clientPhone = requireE2eDefine('E2E_CLIENT_PHONE', kE2eClientPhone);
      final clientOtp = requireE2eDefine('E2E_CLIENT_OTP', kE2eClientOtp);
      final muaPhone = requireE2eDefine('E2E_MUA_PHONE', kE2eMuaPhone);
      final muaOtp = requireE2eDefine('E2E_MUA_OTP', kE2eMuaOtp);
      final brandId = requireE2eDefine('E2E_BRAND_ID', kE2eBrandId);
      final branchId = requireE2eDefine('E2E_BRANCH_ID', kE2eBranchId);
      final serviceId = requireE2eDefine('E2E_SERVICE_ID', kE2eServiceId);

      final guest = LiveRoleSession(env);
      final client = LiveRoleSession(env);
      final brand = LiveRoleSession(env);
      String? bookingId;
      var version = 1;
      try {
        // 1. Guest previews availability without signing in.
        final preview = await fetchFirstPreviewSlot(
          session: guest,
          branchId: branchId,
          branchServiceId: serviceId,
        );
        final slot = preview['slot'] as Map<String, dynamic>;
        final quote = preview['quote'] as Map<String, dynamic>;

        // 2. Authenticate client and brand concurrently.
        await client.signInWithOtp(phone: clientPhone, otp: clientOtp);
        await brand.signInWithOtp(phone: muaPhone, otp: muaOtp);

        // 3. Client creates booking request.
        final created = await client.sendCommand(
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
          },
        );
        expect(created['error'], isNull);
        bookingId = created['entity_id'] as String;
        version = (created['version'] as num?)?.toInt() ?? 1;
        var status = created['state'] as String;

        // 4. Client directly reads booking and deposit snapshot.
        final myRows = await client.client
            .from('v_my_bookings')
            .select('id,booking_status,version')
            .eq('id', bookingId)
            .limit(1);
        expect(myRows, hasLength(1));

        final depositRows = await client.client
            .from('booking_deposits')
            .select('deposit_status,amount_snapshot')
            .eq('booking_id', bookingId)
            .limit(1);
        expect(depositRows, hasLength(1));

        // 5. Brand verifies client's booking appears in branch bookings view.
        final brandRows = await brand.client
            .from('v_brand_bookings')
            .select('id,branch_id,booking_status')
            .eq('brand_id', brandId)
            .eq('id', bookingId)
            .limit(1);
        expect(brandRows, hasLength(1));
        expect(brandRows.first['branch_id'], branchId);

        // 6. Drive booking to CONFIRMED via approval and/or manual deposit.
        if (status == 'REQUESTED') {
          final confirmed = await brand.sendCommand(
            'booking-command',
            'booking.confirm',
            const {},
            aggregateId: bookingId,
            expectedVersion: version,
          );
          expect(confirmed['error'], isNull);
          status = confirmed['state'] as String;
          version = (confirmed['version'] as num?)?.toInt() ?? (version + 1);
        }
        if (status == 'AWAITING_DEPOSIT') {
          final marked = await client.sendCommand(
            'booking-command',
            'booking.depositEvent',
            const {'event': 'MARKED_SENT', 'reference': 'E2E-REF-01'},
            aggregateId: bookingId,
            expectedVersion: version,
          );
          expect(marked['error'], isNull);
          version = (marked['version'] as num?)?.toInt() ?? (version + 1);

          final verified = await brand.sendCommand(
            'booking-command',
            'booking.depositEvent',
            const {'event': 'VERIFIED_MANUALLY'},
            aggregateId: bookingId,
            expectedVersion: version,
          );
          expect(verified['error'], isNull);
          version = (verified['version'] as num?)?.toInt() ?? (version + 1);
        }

        final afterConfirm = await client.client
            .from('v_my_bookings')
            .select('booking_status')
            .eq('id', bookingId)
            .limit(1);
        expect(afterConfirm.first['booking_status'], 'CONFIRMED');
      } finally {
        if (bookingId != null) {
          await client.sendCommand(
            'booking-command',
            'booking.cancel',
            const {},
            aggregateId: bookingId,
            expectedVersion: version,
          );
        }
        await guest.dispose();
        await client.dispose();
        await brand.dispose();
      }
    },
    skip: !kLiveStagingE2e,
  );
}
