import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:uuid/uuid.dart';

import 'package:beauty/core/result.dart';
import 'package:beauty/core/command/command_envelope.dart';
import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/command/idempotency_store.dart';

typedef CommandTransport = Future<Map<String, dynamic>> Function(
  CommandEnvelope envelope,
);

Object? _normalize(Object? value) {
  if (value is Map) {
    final entries =
        value.entries
            .map((entry) => MapEntry(entry.key as String, entry.value))
            .toList()
          ..sort((a, b) => a.key.compareTo(b.key));
    return {for (final entry in entries) entry.key: _normalize(entry.value)};
  }
  if (value is List) return value.map(_normalize).toList();
  return value;
}

String _hashJson(Object value) =>
    sha256.convert(utf8.encode(jsonEncode(value))).toString();

class CommandClient {
  CommandClient({
    required this._transport,
    required this._idempotencyStore,
    required this._scope,
    String Function()? newId,
    Future<void> Function(Duration)? delay,
    DateTime Function()? now,
  }) : _newId = newId ?? const Uuid().v4,
       _delay = delay ?? Future<void>.delayed,
       _now = now ?? DateTime.now;

  final CommandTransport _transport;
  final IdempotencyStore _idempotencyStore;
  final String _scope;
  final String Function() _newId;
  final Future<void> Function(Duration) _delay;
  final DateTime Function() _now;
  static const _storagePrefix = 'beauty.command.';
  static const _retryDelays = [
    Duration(seconds: 1),
    Duration(seconds: 2),
    Duration(seconds: 4),
  ];
  final _inFlight =
      <String, (String, Future<Result<CommandResponse, CommandError>>)>{};

  /// [intentId] identifies one user action. Send the same ID when the user
  /// retries that action so an ambiguous earlier attempt reuses its key.
  Future<Result<CommandResponse, CommandError>> send(
    String command,
    Map<String, dynamic> payload, {
    required String intentId,
    String? aggregateId,
    int? expectedVersion,
    String? idempotencyKey,
  }) {
    final storageKey =
        '$_storagePrefix${_hashJson([_scope, command, intentId])}';
    final snapshot =
        jsonDecode(jsonEncode(_normalize(payload))) as Map<String, dynamic>;
    final fingerprint = _hashJson([snapshot, aggregateId, expectedVersion]);
    final inFlightFingerprint = jsonEncode([fingerprint, idempotencyKey]);
    final existing = _inFlight[storageKey];
    if (existing != null) {
      if (existing.$1 != inFlightFingerprint) {
        throw ArgumentError('Intent already in use');
      }
      return existing.$2;
    }
    final future = _send(
      command,
      snapshot,
      storageKey,
      aggregateId,
      expectedVersion,
      idempotencyKey,
      fingerprint,
    );
    _inFlight[storageKey] = (inFlightFingerprint, future);
    return future.then(
      (result) {
        _inFlight.remove(storageKey);
        return result;
      },
      onError: (Object error, StackTrace stack) {
        _inFlight.remove(storageKey);
        Error.throwWithStackTrace(error, stack);
      },
    );
  }

  /// Deletes pending keys of intents the user abandoned more than [maxAge] ago.
  Future<void> purgeStale({Duration maxAge = const Duration(days: 7)}) async {
    final Map<String, String> entries;
    try {
      entries = await _idempotencyStore.readAll();
    } catch (_) {
      return;
    }
    final cutoff = _now().toUtc().subtract(maxAge);
    for (final MapEntry(:key, :value) in entries.entries) {
      if (!key.startsWith(_storagePrefix) || _inFlight.containsKey(key)) {
        continue;
      }
      DateTime? createdAt;
      try {
        final entry = jsonDecode(value) as Map<String, dynamic>;
        createdAt = DateTime.tryParse(entry['created_at'] as String? ?? '');
      } catch (_) {
        createdAt = null;
      }
      if (createdAt == null || createdAt.isBefore(cutoff)) await _clear(key);
    }
  }

  Future<void> _clear(String storageKey) async {
    try {
      await _idempotencyStore.delete(storageKey);
    } catch (_) {
      // A stale key is safe to replay; do not hide a confirmed response.
    }
  }

  Future<Result<CommandResponse, CommandError>> _send(
    String command,
    Map<String, dynamic> payload,
    String storageKey,
    String? aggregateId,
    int? expectedVersion,
    String? idempotencyKey,
    String fingerprint,
  ) async {
    final saved = await _idempotencyStore.read(storageKey);
    String key;
    if (saved != null) {
      final entry = jsonDecode(saved) as Map<String, dynamic>;
      if (entry['fingerprint'] != fingerprint ||
          (idempotencyKey != null && entry['key'] != idempotencyKey)) {
        throw ArgumentError('Intent already has a different request');
      }
      key = entry['key'] as String;
    } else {
      key = idempotencyKey ?? _newId();
      await _idempotencyStore.write(
        storageKey,
        jsonEncode({
          'key': key,
          'fingerprint': fingerprint,
          'created_at': _now().toUtc().toIso8601String(),
        }),
      );
    }
    for (var attempt = 0; ; attempt++) {
      final envelope = CommandEnvelope(
        command: command,
        requestId: _newId(),
        idempotencyKey: key,
        payload: payload,
        aggregateId: aggregateId,
        expectedVersion: expectedVersion,
      );
      Map<String, dynamic> json;
      try {
        json = await _transport(envelope);
      } catch (_) {
        return const Result.failure(
          CommandError(
            code: 'TRANSPORT_FAILURE',
            messageKey: 'COMMAND_TRANSPORT_FAILURE',
            retryable: false,
          ),
        );
      }
      try {
        if (json.containsKey('error')) {
          if (json.length > 2 ||
              json.keys.any((key) => key != 'error' && key != 'next_action') ||
              (json.containsKey('next_action') &&
                  json['next_action'] is! String)) {
            throw const FormatException('Invalid command response');
          }
          final error = CommandError.fromJson(
            Map<String, dynamic>.from(json['error'] as Map),
            nextAction: json['next_action'] as String?,
          );
          if (error.retryable) {
            if (attempt == _retryDelays.length) return Result.failure(error);
            await _delay(_retryDelays[attempt]);
            continue;
          }
          await _clear(storageKey);
          return Result.failure(error);
        }
        final response = CommandResponse.fromJson(json);
        await _clear(storageKey);
        return Result.success(response);
      } on TypeError {
        return const Result.failure(
          CommandError(
            code: 'INVALID_RESPONSE',
            messageKey: 'COMMAND_INVALID_RESPONSE',
            retryable: false,
          ),
        );
      } on FormatException {
        return const Result.failure(
          CommandError(
            code: 'INVALID_RESPONSE',
            messageKey: 'COMMAND_INVALID_RESPONSE',
            retryable: false,
          ),
        );
      }
    }
  }
}
