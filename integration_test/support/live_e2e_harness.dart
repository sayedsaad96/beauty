import 'dart:convert';

import 'package:beauty/core/env/env.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

const bool kLiveStagingE2e = bool.fromEnvironment('BEAUTY_E2E_LIVE');
const String kE2eFlavor = String.fromEnvironment(
  'E2E_FLAVOR',
  defaultValue: 'staging',
);

const String kE2eClientPhone = String.fromEnvironment('E2E_CLIENT_PHONE');
const String kE2eClientOtp = String.fromEnvironment('E2E_CLIENT_OTP');
const String kE2eMuaPhone = String.fromEnvironment('E2E_MUA_PHONE');
const String kE2eMuaOtp = String.fromEnvironment('E2E_MUA_OTP');
const String kE2eCenterOwnerPhone = String.fromEnvironment(
  'E2E_CENTER_OWNER_PHONE',
);
const String kE2eCenterOwnerOtp = String.fromEnvironment(
  'E2E_CENTER_OWNER_OTP',
);
const String kE2eCenterManagerPhone = String.fromEnvironment(
  'E2E_CENTER_MANAGER_PHONE',
);
const String kE2eCenterManagerOtp = String.fromEnvironment(
  'E2E_CENTER_MANAGER_OTP',
);
const String kE2eModelPhone = String.fromEnvironment('E2E_MODEL_PHONE');
const String kE2eModelOtp = String.fromEnvironment('E2E_MODEL_OTP');

const String kE2eBrandId = String.fromEnvironment('E2E_BRAND_ID');
const String kE2eBranchId = String.fromEnvironment('E2E_BRANCH_ID');
const String kE2eOtherBranchId = String.fromEnvironment('E2E_OTHER_BRANCH_ID');
const String kE2eOtherBranchServiceId = String.fromEnvironment(
  'E2E_OTHER_BRANCH_SERVICE_ID',
);
const String kE2eServiceId = String.fromEnvironment('E2E_SERVICE_ID');
const String kE2eStartedBookingId = String.fromEnvironment(
  'E2E_STARTED_BOOKING_ID',
);
const String kE2eStartedBookingVersion = String.fromEnvironment(
  'E2E_STARTED_BOOKING_VERSION',
);
const String kE2eCollabSessionId = String.fromEnvironment(
  'E2E_COLLAB_SESSION_ID',
);
const bool kE2eVerificationEnabled = bool.fromEnvironment(
  'E2E_VERIFICATION_ENABLED',
);
const String kE2eCastingId = String.fromEnvironment('E2E_CASTING_ID');
const String kE2eFounderCode = String.fromEnvironment('E2E_FOUNDER_CODE');

String requireE2eDefine(String name, String value) {
  final trimmed = value.trim();
  if (trimmed.isEmpty) {
    throw StateError(
      'Missing --dart-define=$name=... for BEAUTY_E2E_LIVE=true',
    );
  }
  return trimmed;
}

Env loadLiveE2eEnv() => Env.fromEnvironment(expectedFlavor: kE2eFlavor);

/// Independent Supabase client session per role so cross-party E2E flows
/// can authenticate two users simultaneously without clobbering tokens.
final class LiveRoleSession {
  LiveRoleSession(this.env)
    : client = SupabaseClient(
        env.supabaseUrl,
        env.supabasePublishableKey,
        authOptions: const AuthClientOptions(autoRefreshToken: false),
      );

  final Env env;
  final SupabaseClient client;
  final Uuid _uuid = const Uuid();

  Future<void> signInWithOtp({
    required String phone,
    required String otp,
  }) async {
    await client.auth.signInWithOtp(phone: phone);
    final res = await client.auth.verifyOTP(
      phone: phone,
      token: otp,
      type: OtpType.sms,
    );
    if (res.session == null && client.auth.currentSession == null) {
      throw StateError('OTP verification did not establish a session.');
    }
  }

  Future<Map<String, dynamic>> sendCommand(
    String functionName,
    String command,
    Map<String, dynamic> payload, {
    String? aggregateId,
    int? expectedVersion,
    String? intentId,
  }) async {
    final requestId = _uuid.v4();
    final idempotencyKey = intentId ?? _uuid.v4();
    final body = <String, dynamic>{
      'command': command,
      'request_id': requestId,
      'idempotency_key': idempotencyKey,
      'aggregate_id': aggregateId,
      'expected_version': expectedVersion,
      'payload': payload,
    };
    final session = client.auth.currentSession;
    final headers = session == null
        ? null
        : <String, String>{'Authorization': 'Bearer ${session.accessToken}'};

    Object? data;
    try {
      final response = await client.functions
          .invoke(functionName, headers: headers, body: body)
          .timeout(const Duration(seconds: 20));
      data = response.data;
    } on FunctionsHttpException catch (exception) {
      data = exception.details;
    }
    if (data is Map<String, dynamic>) return data;
    if (data is String && data.isNotEmpty) {
      final decoded = jsonDecode(data);
      if (decoded is Map<String, dynamic>) return decoded;
    }
    throw StateError('Unexpected command response for $command: $data');
  }

  Future<void> dispose() async {
    try {
      if (client.auth.currentSession != null) {
        await client.auth.signOut();
      }
    } catch (_) {
      // Ignore sign-out errors during cleanup.
    }
    await client.dispose();
  }
}

/// Finds the first available slot over the next 7 days via `booking.preview`.
Future<Map<String, dynamic>> fetchFirstPreviewSlot({
  required LiveRoleSession session,
  required String branchId,
  required String branchServiceId,
  String locationMode = 'IN_BRANCH',
  String executionMode = 'SEQUENTIAL',
  int startOffsetDays = 1,
}) async {
  final today = DateTime.now().toUtc();
  for (var offset = startOffsetDays; offset < startOffsetDays + 7; offset++) {
    final date = today.add(Duration(days: offset));
    final dateIso =
        '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}';
    final res = await session.sendCommand(
      'booking-command',
      'booking.preview',
      {
        'branch_id': branchId,
        'date': dateIso,
        'location_mode': locationMode,
        'items': [
          {
            'branch_service_id': branchServiceId,
            'quantity': 1,
            'execution_mode': executionMode,
            'schedule_group': 0,
          },
        ],
      },
    );
    if (res.containsKey('error')) continue;
    final nextAction = res['next_action'];
    if (nextAction is! String || nextAction.isEmpty) continue;
    final decoded = jsonDecode(nextAction) as Map<String, dynamic>;
    final slots = (decoded['slots'] as List? ?? const [])
        .cast<Map<String, dynamic>>();
    if (slots.isNotEmpty) {
      return {
        'slot': slots.first,
        'quote': decoded['quote'] as Map<String, dynamic>,
        'date': dateIso,
      };
    }
  }
  throw StateError('No open booking preview slots found in the next 7 days.');
}
