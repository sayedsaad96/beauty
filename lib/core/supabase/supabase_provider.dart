import 'dart:async';

import 'package:beauty/core/command/command_client.dart';
import 'package:beauty/core/command/command_envelope.dart';
import 'package:beauty/core/command/idempotency_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

final supabaseClientProvider = Provider<SupabaseClient>(
  (ref) => Supabase.instance.client,
);

final supabaseAuthStateProvider = StreamProvider<AuthState>(
  (ref) => ref.watch(supabaseClientProvider).auth.onAuthStateChange,
);

final _commandActorProvider = Provider<String?>((ref) {
  ref.watch(supabaseAuthStateProvider);
  return ref.watch(supabaseClientProvider).auth.currentSession?.user.id;
});

final commandIdempotencyStoreProvider = Provider<IdempotencyStore>(
  (ref) => const _SecureIdempotencyStore(FlutterSecureStorage()),
);

final commandClientProvider = Provider<CommandClient>((ref) {
  final client = ref.watch(supabaseClientProvider);
  final actorId = ref.watch(_commandActorProvider);
  final commandClient = CommandClient(
    scope: actorId ?? 'guest',
    idempotencyStore: ref.watch(commandIdempotencyStoreProvider),
    transport: (envelope) => _invokeCommand(client, actorId, envelope),
  );
  unawaited(commandClient.purgeStale());
  return commandClient;
});

const _guestAllowedCommands = <String>{
  'share.resolve',
  'attribution.touch',
  'booking.preview',
};

Future<Map<String, dynamic>> _invokeCommand(
  SupabaseClient client,
  String? actorId,
  CommandEnvelope envelope,
) async {
  final session = client.auth.currentSession;
  if (session?.user.id != actorId) {
    // An earlier request might have reached the server. Keep its pending key.
    throw StateError('The Supabase account changed during the command.');
  }
  final guestAllowed = _guestAllowedCommands.contains(envelope.command);
  if (session == null && !guestAllowed) {
    return _commandFailure('UNAUTHENTICATED', 'AUTH_REQUIRED');
  }

  final prefix = envelope.command.split('.').first;
  final function = switch (envelope.command) {
    'portfolio.save' => 'retention-command',
    'review.reply' => 'brand-command',
    'review.submitService' ||
    'review.submitCollaboration' ||
    'review.report' => 'review-command',
    'model.portfolioUpsert' => 'media-command',
    'model.register' || 'model.updateProfile' => 'account-command',
    'model.setOpenCall' => 'collab-command',
    _ => switch (prefix) {
      'account' => 'account-command',
      'system' => 'system-command',
      'brand' ||
      'branch' ||
      'branchService' ||
      'service' ||
      'resource' ||
      'policy' ||
      'timeBlock' ||
      'crm' ||
      'commission' ||
      'subscription' => 'brand-command',
      'media' || 'portfolio' => 'media-command',
      'share' || 'attribution' => 'link-command',
      'founder' => 'founder-command',
      'booking' => 'booking-command',
      'retention' || 'loyalty' || 'follow' || 'referral' => 'retention-command',
      'safety' || 'homeVisit' => 'safety-command',
      'rights' => 'rights-command',
      'verification' => 'verification-command',
      'casting' ||
      'collaboration' ||
      'collab' ||
      'directory' => 'collab-command',
      _ => null,
    },
  };
  if (function == null) {
    return _commandFailure('VALIDATION_ERROR', 'COMMAND_ROUTE_NOT_ALLOWED');
  }

  Object? data;
  try {
    final headers = session == null
        ? const <String, String>{}
        : <String, String>{'Authorization': 'Bearer ${session.accessToken}'};
    final response = await client.functions
        .invoke(
          function,
          headers: headers.isEmpty ? null : headers,
          body: envelope.toJson(),
        )
        .timeout(const Duration(seconds: 15));
    data = response.data;
  } on FunctionsHttpException catch (exception) {
    // Non-2xx function responses still carry the command error envelope.
    data = exception.details;
  }
  if (data is Map<String, dynamic>) return data;
  throw const FormatException(
    'The function did not return a command envelope.',
  );
}

Map<String, dynamic> _commandFailure(String code, String messageKey) => {
  'error': {'code': code, 'message_key': messageKey, 'retryable': false},
};

final class _SecureIdempotencyStore implements IdempotencyStore {
  const _SecureIdempotencyStore(this._storage);

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<Map<String, String>> readAll() => _storage.readAll();

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}
