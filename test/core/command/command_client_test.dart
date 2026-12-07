import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:beauty/core/command/command_client.dart';
import 'package:beauty/core/command/command_envelope.dart';
import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/command/idempotency_store.dart';
import 'package:flutter_test/flutter_test.dart';

class MemoryStore implements IdempotencyStore {
  final values = <String, String>{};
  @override
  Future<String?> read(String key) async => values[key];
  @override
  Future<Map<String, String>> readAll() async => Map.of(values);
  @override
  Future<void> write(String key, String value) async {
    values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    values.remove(key);
  }
}

Map<String, dynamic> success(String id) => {
  'request_id': id,
  'entity_id': 'entity',
  'state': 'ACTIVE',
  'version': 1,
  'next_action': null,
  'audit_event_id': 'audit',
};
Map<String, dynamic> failure(String code, bool retryable) => {
  'error': {'code': code, 'message_key': 'MESSAGE', 'retryable': retryable},
};

void main() {
  test('AT-50 retry retains key, changes request id, and backs off', () async {
    final store = MemoryStore();
    final attempts = <CommandEnvelope>[];
    final delays = <Duration>[];
    var id = 0;
    final client = CommandClient(
      scope: 'user',
      idempotencyStore: store,
      newId: () =>
          '${(id++).toString().padLeft(8, '0')}-0000-4000-8000-000000000001',
      delay: (d) async {
        delays.add(d);
      },
      transport: (envelope) async {
        attempts.add(envelope);
        return attempts.length < 4
            ? failure('CONFLICT_RETRY', true)
            : success(envelope.requestId);
      },
    );
    final result = await client.send(
      'account.updateProfile',
      {},
      intentId: 'intent',
    );
    expect(result.value?.state, 'ACTIVE');
    expect(attempts.map((e) => e.idempotencyKey).toSet(), hasLength(1));
    expect(attempts.map((e) => e.requestId).toSet(), hasLength(4));
    expect(delays, [
      const Duration(seconds: 1),
      const Duration(seconds: 2),
      const Duration(seconds: 4),
    ]);
    expect(store.values, isEmpty);
  });

  test('nonretryable error is terminal and not retried', () async {
    final store = MemoryStore();
    var attempts = 0;
    final client = CommandClient(
      scope: 'user',
      idempotencyStore: store,
      transport: (e) async {
        attempts++;
        return failure('HOLD_EXPIRED', false)
          ..['next_action'] = 'REBOOK_OR_REFUND';
      },
    );
    final result = await client.send('booking.confirm', {}, intentId: 'intent');
    expect(attempts, 1);
    expect(result.error?.code, 'HOLD_EXPIRED');
    expect(result.error?.nextAction, 'REBOOK_OR_REFUND');
    expect(store.values, isEmpty);
  });

  test('ambiguous failure preserves key for later invocation', () async {
    final store = MemoryStore();
    final keys = <String>[];
    var calls = 0;
    final client = CommandClient(
      scope: 'user',
      idempotencyStore: store,
      transport: (e) async {
        keys.add(e.idempotencyKey);
        if (calls++ == 0) throw Exception('secret');
        return success(e.requestId);
      },
    );
    final first = await client.send(
      'account.updateProfile',
      {},
      intentId: 'intent',
    );
    expect(first.error?.messageKey, 'COMMAND_TRANSPORT_FAILURE');
    expect(store.values, hasLength(1));
    await client.send('account.updateProfile', {}, intentId: 'intent');
    expect(keys[0], keys[1]);
    expect(store.values, isEmpty);
  });

  test('all response fixtures parse', () {
    final fixtures = Directory('contracts/fixtures')
        .listSync()
        .whereType<File>()
        .where((f) => f.path.endsWith('.response.json'));
    expect(fixtures, isNotEmpty);
    for (final file in fixtures) {
      final response = CommandResponse.fromJson(
        jsonDecode(file.readAsStringSync()) as Map<String, dynamic>,
      );
      expect(response.state, isNotEmpty, reason: file.path);
    }
  });
  test('all canonical errors parse', () {
    final schema = jsonDecode(
      File('contracts/schemas/error.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final properties = schema['properties'] as Map<String, dynamic>;
    final definition = properties['code'] as Map<String, dynamic>;
    final codes = (definition['enum'] as List<dynamic>).cast<String>();
    expect(CommandError.canonicalCodes, codes.toSet());
    for (final code in codes) {
      final error = CommandError.fromJson({
        'code': code,
        'message_key': 'KEY',
        'retryable': code == 'CONFLICT_RETRY',
      });
      expect(error.code, code);
    }
  });

  test('malformed success keeps its pending key', () async {
    final store = MemoryStore();
    final client = CommandClient(
      scope: 'user',
      idempotencyStore: store,
      transport: (_) async => success('invalid-request-id'),
    );

    final result = await client.send('system.ping', {}, intentId: 'ping');

    expect(result.error?.code, 'INVALID_RESPONSE');
    expect(store.values, hasLength(1));
  });

  test('exhausted retries retain key', () async {
    final store = MemoryStore();
    var attempts = 0;
    final client = CommandClient(
      scope: 'user',
      idempotencyStore: store,
      delay: (_) async {},
      transport: (_) async {
        attempts++;
        return failure('CONFLICT_RETRY', true);
      },
    );
    final result = await client.send('test.command', {}, intentId: 'intent');
    expect(result.error?.code, 'CONFLICT_RETRY');
    expect(attempts, 4);
    expect(store.values, hasLength(1));
  });

  test('same concurrent intent shares one attempt', () async {
    final store = MemoryStore();
    final response = Completer<Map<String, dynamic>>();
    final attempts = <CommandEnvelope>[];
    final client = CommandClient(
      scope: 'user',
      idempotencyStore: store,
      transport: (envelope) {
        attempts.add(envelope);
        return response.future;
      },
    );
    final first = client.send('test.command', {}, intentId: 'intent');
    final second = client.send('test.command', {}, intentId: 'intent');
    await Future<void>.delayed(Duration.zero);
    expect(attempts, hasLength(1));
    response.complete(success(attempts.single.requestId));
    expect((await first).isSuccess, isTrue);
    expect((await second).isSuccess, isTrue);
  });

  test(
    'changed persisted intent is rejected after restart without losing key',
    () async {
      final store = MemoryStore();
      final keys = <String>[];
      final first = CommandClient(
        scope: 'user',
        idempotencyStore: store,
        transport: (e) async {
          keys.add(e.idempotencyKey);
          throw Exception();
        },
      );
      await first.send('test.command', {
        'name': 'original',
      }, intentId: 'intent');
      final restarted = CommandClient(
        scope: 'user',
        idempotencyStore: store,
        transport: (e) async {
          keys.add(e.idempotencyKey);
          return success(e.requestId);
        },
      );
      await expectLater(
        restarted.send('test.command', {'name': 'changed'}, intentId: 'intent'),
        throwsArgumentError,
      );
      expect(store.values, hasLength(1));
      await restarted.send('test.command', {
        'name': 'original',
      }, intentId: 'intent');
      expect(keys[0], keys[1]);
      expect(store.values, isEmpty);
    },
  );

  test('explicit key is recovered and cleared', () async {
    final store = MemoryStore();
    final keys = <String>[];
    final client = CommandClient(
      scope: 'user',
      idempotencyStore: store,
      transport: (e) async {
        keys.add(e.idempotencyKey);
        if (keys.length == 1) throw Exception();
        return success(e.requestId);
      },
    );
    await client.send(
      'test.command',
      {},
      intentId: 'intent',
      idempotencyKey: 'explicit',
    );
    await client.send(
      'test.command',
      {},
      intentId: 'intent',
      idempotencyKey: 'explicit',
    );
    expect(keys, ['explicit', 'explicit']);
    expect(store.values, isEmpty);
  });

  test(
    'purge removes abandoned and legacy keys but keeps recent ones',
    () async {
      final store = MemoryStore();
      var now = DateTime.utc(2026, 12, 1);
      final client = CommandClient(
        scope: 'user',
        idempotencyStore: store,
        now: () => now,
        transport: (_) async => throw Exception(),
      );
      await client.send('test.command', {}, intentId: 'abandoned');
      now = DateTime.utc(2026, 12, 9);
      await client.send('test.command', {}, intentId: 'recent');
      store.values['beauty.command.legacy'] = jsonEncode({'key': 'k'});
      store.values['other.key'] = 'kept';

      await client.purgeStale();

      expect(store.values, hasLength(2));
      expect(store.values['other.key'], 'kept');
      final remaining = store.values.entries
          .singleWhere((entry) => entry.key != 'other.key')
          .value;
      expect(jsonDecode(remaining)['created_at'], '2026-12-09T00:00:00.000Z');
    },
  );

  test('purge keeps the key of an in-flight intent', () async {
    final store = MemoryStore();
    final response = Completer<Map<String, dynamic>>();
    var now = DateTime.utc(2026, 12, 1);
    late CommandEnvelope sent;
    final client = CommandClient(
      scope: 'user',
      idempotencyStore: store,
      now: () => now,
      transport: (envelope) {
        sent = envelope;
        return response.future;
      },
    );
    final pending = client.send('test.command', {}, intentId: 'intent');
    await Future<void>.delayed(Duration.zero);
    now = DateTime.utc(2026, 12, 30);

    await client.purgeStale();

    expect(store.values, hasLength(1));
    response.complete(success(sent.requestId));
    expect((await pending).isSuccess, isTrue);
  });

  test('malformed error preserves the key', () async {
    final store = MemoryStore();
    var attempts = 0;
    final client = CommandClient(
      scope: 'user',
      idempotencyStore: store,
      transport: (_) async {
        attempts++;
        return failure('RATE_LIMITED', true);
      },
    );
    final result = await client.send('test.command', {}, intentId: 'intent');
    expect(result.error?.code, 'INVALID_RESPONSE');
    expect(attempts, 1);
    expect(store.values, hasLength(1));
  });
}
