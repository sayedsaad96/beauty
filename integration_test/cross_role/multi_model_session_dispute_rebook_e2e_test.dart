import 'package:beauty/app/app.dart' show appLocalizationDelegates;
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/booking/rebook/presentation/rebook_banner.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/live_e2e_harness.dart';

/// M10-12 cross-role E2E suite (AT-29, AT-30, AT-35, AT-39, AT-40, AT-41, AT-42, AT-52, AT-55, AT-60, AT-61, AT-62).
/// Run live staging cross-role flow with `--dart-define=BEAUTY_E2E_LIVE=true`.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
    'AT-51 AT-63 rebook banner shows current-price disclaimer without commission claims',
    (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('ar'),
          localizationsDelegates: appLocalizationDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: RebookBanner()),
        ),
      );
      await tester.pumpAndSettle();
      expect(
        find.textContaining('الأسعار والتوافر وفق التحديث الحالي'),
        findsOneWidget,
      );
      expect(find.textContaining('عمولة'), findsNothing);
    },
  );

  testWidgets(
    'AT-29 AT-30 AT-35 AT-39 AT-40 AT-41 AT-42 AT-52 AT-55 AT-60 AT-61 AT-62 cross-role dispute & rebook',
    (tester) async {
      final env = loadLiveE2eEnv();
      final clientPhone = requireE2eDefine('E2E_CLIENT_PHONE', kE2eClientPhone);
      final clientOtp = requireE2eDefine('E2E_CLIENT_OTP', kE2eClientOtp);
      final muaPhone = requireE2eDefine('E2E_MUA_PHONE', kE2eMuaPhone);
      final muaOtp = requireE2eDefine('E2E_MUA_OTP', kE2eMuaOtp);
      final branchId = requireE2eDefine('E2E_BRANCH_ID', kE2eBranchId);
      final serviceId = requireE2eDefine('E2E_SERVICE_ID', kE2eServiceId);

      final client = LiveRoleSession(env);
      final brand = LiveRoleSession(env);
      String? futureBookingId;
      var futureBookingVersion = 1;
      String? rebookedId;
      var rebookedVersion = 1;
      try {
        await client.signInWithOtp(phone: clientPhone, otp: clientOtp);
        await brand.signInWithOtp(phone: muaPhone, otp: muaOtp);

        // 1. Verify server blocks completing a future booking (BOOKING_NOT_STARTED).
        final firstPreview = await fetchFirstPreviewSlot(
          session: client,
          branchId: branchId,
          branchServiceId: serviceId,
        );
        final slot1 = firstPreview['slot'] as Map<String, dynamic>;
        final quote1 = firstPreview['quote'] as Map<String, dynamic>;
        final booked = await client.sendCommand(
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
            'start_at_utc': slot1['start_at_utc'],
            'plan_kind': slot1['plan_kind'],
            'quote_hash': quote1['quote_hash'],
          },
        );
        expect(booked['error'], isNull);
        futureBookingId = booked['entity_id'] as String;
        futureBookingVersion = (booked['version'] as num?)?.toInt() ?? 1;
        var status = booked['state'] as String;

        if (status == 'REQUESTED') {
          final conf = await brand.sendCommand(
            'booking-command',
            'booking.confirm',
            const {},
            aggregateId: futureBookingId,
            expectedVersion: futureBookingVersion,
          );
          expect(conf['error'], isNull);
          status = conf['state'] as String;
          futureBookingVersion =
              (conf['version'] as num?)?.toInt() ?? (futureBookingVersion + 1);
        }
        if (status == 'AWAITING_DEPOSIT') {
          final ver = await brand.sendCommand(
            'booking-command',
            'booking.depositEvent',
            const {'event': 'VERIFIED_MANUALLY'},
            aggregateId: futureBookingId,
            expectedVersion: futureBookingVersion,
          );
          expect(ver['error'], isNull);
          futureBookingVersion =
              (ver['version'] as num?)?.toInt() ?? (futureBookingVersion + 1);
        }

        final earlyComplete = await brand.sendCommand(
          'booking-command',
          'booking.complete',
          const {},
          aggregateId: futureBookingId,
          expectedVersion: futureBookingVersion,
        );
        final earlyErr = earlyComplete['error'] as Map<String, dynamic>?;
        expect(earlyErr?['message_key'], 'BOOKING_NOT_STARTED');

        // 2. Complete -> ack -> dispute -> rebook on a fixture booking whose start time has already passed.
        final startedBookingId = requireE2eDefine(
          'E2E_STARTED_BOOKING_ID',
          kE2eStartedBookingId,
        );
        var version =
            int.tryParse(kE2eStartedBookingVersion.trim()) ??
            (throw StateError(
              'Missing valid --dart-define=E2E_STARTED_BOOKING_VERSION=<int>',
            ));

        final completed = await brand.sendCommand(
          'booking-command',
          'booking.complete',
          const {},
          aggregateId: startedBookingId,
          expectedVersion: version,
        );
        expect(completed['error'], isNull);
        version = (completed['version'] as num?)?.toInt() ?? (version + 1);

        final acked = await client.sendCommand(
          'booking-command',
          'booking.clientAckCompletion',
          const {},
          aggregateId: startedBookingId,
          expectedVersion: version,
        );
        expect(acked['error'], isNull);
        version = (acked['version'] as num?)?.toInt() ?? (version + 1);

        final disputed = await client.sendCommand(
          'booking-command',
          'booking.reportDispute',
          const {'reason_code': 'QUALITY'},
          aggregateId: startedBookingId,
          expectedVersion: version,
        );
        expect(disputed['error'], isNull);

        final clientDisputes = await client.client
            .from('booking_disputes')
            .select('id,reason_code')
            .eq('booking_id', startedBookingId)
            .limit(1);
        final brandDisputes = await brand.client
            .from('booking_disputes')
            .select('id,reason_code')
            .eq('booking_id', startedBookingId)
            .limit(1);
        expect(clientDisputes, hasLength(1));
        expect(brandDisputes, hasLength(1));

        if (kE2eCollabSessionId.trim().isNotEmpty) {
          final sessionRows = await brand.client
              .from('collaboration_sessions')
              .select('id,session_status')
              .eq('id', kE2eCollabSessionId.trim())
              .limit(1);
          expect(sessionRows, hasLength(1));
        }

        // 3. Rebook linked to the completed/disputed booking.
        final secondPreview = await fetchFirstPreviewSlot(
          session: client,
          branchId: branchId,
          branchServiceId: serviceId,
          startOffsetDays: 3,
        );
        final slot2 = secondPreview['slot'] as Map<String, dynamic>;
        final quote2 = secondPreview['quote'] as Map<String, dynamic>;
        final rebook = await client.sendCommand(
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
            'start_at_utc': slot2['start_at_utc'],
            'plan_kind': slot2['plan_kind'],
            'quote_hash': quote2['quote_hash'],
            'rebook_source': {'type': 'BOOKING', 'id': startedBookingId},
          },
        );
        expect(rebook['error'], isNull);
        rebookedId = rebook['entity_id'] as String;
        rebookedVersion = (rebook['version'] as num?)?.toInt() ?? 1;

        final links = await client.client
            .from('rebook_source_links')
            .select('source_type,source_id')
            .eq('new_booking_id', rebookedId)
            .limit(1);
        expect(links, hasLength(1));
        expect(links.first['source_id'], startedBookingId);
      } finally {
        if (futureBookingId != null) {
          await brand.sendCommand(
            'booking-command',
            'booking.cancel',
            const {'reason_code': 'E2E_CLEANUP'},
            aggregateId: futureBookingId,
            expectedVersion: futureBookingVersion,
          );
        }
        if (rebookedId != null) {
          await client.sendCommand(
            'booking-command',
            'booking.cancel',
            const {},
            aggregateId: rebookedId,
            expectedVersion: rebookedVersion,
          );
        }
        await client.dispose();
        await brand.dispose();
      }
    },
    skip: !kLiveStagingE2e,
  );
}
