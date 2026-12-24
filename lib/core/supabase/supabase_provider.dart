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
  if (session == null) {
    return _commandFailure('UNAUTHENTICATED', 'AUTH_REQUIRED');
  }

  final function = switch (envelope.command.split('.').first) {
    'account' => 'account-command',
    'system' => 'system-command',
    'brand' ||
    'branch' ||
    'branchService' ||
    'service' ||
    'resource' ||
    'policy' ||
    'timeBlock' ||
    'crm' => 'brand-command',
    'review' => envelope.command == 'review.reply' ? 'brand-command' : null,
    'media' || 'portfolio' => 'media-command',
    'model' =>
      envelope.command == 'model.portfolioUpsert' ? 'media-command' : null,
    'share' || 'attribution' => 'link-command',
    'founder' => 'founder-command',
    _ => null,
  };
  if (function == null) {
    return _commandFailure('VALIDATION_ERROR', 'COMMAND_ROUTE_NOT_ALLOWED');
  }

  Object? data;
  try {
    final response = await client.functions
        .invoke(
          function,
          headers: {'Authorization': 'Bearer ${session.accessToken}'},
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
