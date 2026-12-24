import 'package:beauty/core/command/idempotency_store.dart';
import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _Supabase extends Mock implements SupabaseClient {}

class _Auth extends Mock implements GoTrueClient {}

class _Functions extends Mock implements FunctionsClient {}

class _Store implements IdempotencyStore {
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

const _actor = '51dfc8d6-f769-4d41-aaa7-3692a1f88e92';
const _otherActor = '51dfc8d6-f769-4d41-aaa7-3692a1f88e93';
const _token = 'test-access-token';
const _headers = {'Authorization': 'Bearer $_token'};

Session _session(String actor) => Session(
  accessToken: _token,
  tokenType: 'bearer',
  user: User(
    id: actor,
    appMetadata: const {},
    userMetadata: const {},
    aud: 'authenticated',
    createdAt: '2026-01-01T00:00:00Z',
  ),
);

void main() {
  late _Auth auth;
  late _Functions functions;
  late _Store store;
  late ProviderContainer container;
  late Session session;

  setUp(() {
    final supabase = _Supabase();
    auth = _Auth();
    functions = _Functions();
    store = _Store();
    session = _session(_actor);
    when(() => supabase.auth).thenReturn(auth);
    when(() => supabase.functions).thenReturn(functions);
    when(() => auth.currentSession).thenAnswer((_) => session);
    when(() => auth.onAuthStateChange).thenAnswer(
      (_) => Stream.value(AuthState(AuthChangeEvent.initialSession, session)),
    );
    container = ProviderContainer(
      overrides: [
        supabaseClientProvider.overrideWithValue(supabase),
        commandIdempotencyStoreProvider.overrideWithValue(store),
      ],
    );
    addTearDown(container.dispose);
  });

  test('exposes the Supabase auth state through Riverpod', () async {
    final subscription = container.listen(supabaseAuthStateProvider, (_, _) {});
    addTearDown(subscription.close);
    final state = await container.read(supabaseAuthStateProvider.future);
    expect(state.event, AuthChangeEvent.initialSession);
    expect(state.session?.user.id, _actor);
  });

  test(
    'AT-50 uses the account endpoint and preserves a command error',
    () async {
      when(
        () => functions.invoke(
          'account-command',
          headers: _headers,
          body: any(named: 'body'),
        ),
      ).thenThrow(
        const FunctionsHttpException(
          status: 400,
          details: {
            'error': {
              'code': 'VALIDATION_ERROR',
              'message_key': 'INVALID_DISPLAY_NAME',
              'retryable': false,
            },
          },
        ),
      );

      final result = await container
          .read(commandClientProvider)
          .send(
            'account.updateProfile',
            {'display_name': 'X'},
            expectedVersion: 1,
            intentId: 'profile-name',
          );

      expect(result.error?.messageKey, 'INVALID_DISPLAY_NAME');
      expect(store.values, isEmpty);
      final invocation = verify(
        () => functions.invoke(
          'account-command',
          headers: _headers,
          body: captureAny(named: 'body'),
        ),
      );
      invocation.called(1);
      expect(invocation.captured.single, containsPair('expected_version', 1));
    },
  );

  test('keeps a pending intent from being sent with a new account', () async {
    final client = container.read(commandClientProvider);
    session = _session(_otherActor);
    final result = await client.send('system.ping', {}, intentId: 'ping');

    expect(result.isSuccess, isFalse);
    expect(store.values, hasLength(1));
    verifyZeroInteractions(functions);
  });

  test(
    'routes brand, media, link, and founder commands to their Edge endpoints',
    () async {
      final cases = <(String, String)>[
        ('brand.create', 'brand-command'),
        ('branch.upsert', 'brand-command'),
        ('policy.publishVersion', 'brand-command'),
        ('media.requestUpload', 'media-command'),
        ('portfolio.publish', 'media-command'),
        ('portfolio.save', 'retention-command'),
        ('retention.rebookService', 'retention-command'),
        ('booking.request', 'booking-command'),
        ('review.reply', 'brand-command'),
        ('review.submitService', 'review-command'),
        ('share.createLink', 'link-command'),
        ('founder.claimInvite', 'founder-command'),
        ('brand.requestProfessionalAccess', 'brand-command'),
        ('model.register', 'account-command'),
        ('model.updateProfile', 'account-command'),
        ('model.portfolioUpsert', 'media-command'),
        ('model.setOpenCall', 'collab-command'),
        ('directory.search', 'collab-command'),
        ('directory.profile', 'collab-command'),
        ('casting.publish', 'collab-command'),
        ('collaboration.offerOrCounter', 'collab-command'),
        ('collab.revealContact', 'collab-command'),
        ('retention.rebookCollaboration', 'retention-command'),
        ('review.submitCollaboration', 'review-command'),
        ('rights.changeOrReport', 'rights-command'),
        ('verification.start', 'verification-command'),
      ];
      for (final (command, endpoint) in cases) {
        when(
          () => functions.invoke(
            endpoint,
            headers: _headers,
            body: any(named: 'body'),
          ),
        ).thenAnswer(
          (_) async => FunctionResponse(
            status: 200,
            data: {
              'request_id': '00000000-0000-4000-8000-000000000001',
              'entity_id': '00000000-0000-4000-8000-000000000002',
              'state': 'OK',
              'version': 1,
              'next_action': null,
              'audit_event_id': '00000000-0000-4000-8000-000000000003',
            },
          ),
        );
        final res = await container
            .read(commandClientProvider)
            .send(command, const {}, intentId: 'route-$command');
        expect(res.isSuccess, isTrue, reason: 'Failed routing $command');
        verify(
          () => functions.invoke(
            endpoint,
            headers: _headers,
            body: any(named: 'body'),
          ),
        ).called(1);
      }
    },
  );

  test('allows guest booking.preview without auth header and denies booking.request', () async {
    final guestSupabase = _Supabase();
    final guestAuth = _Auth();
    final guestFunctions = _Functions();
    when(() => guestSupabase.auth).thenReturn(guestAuth);
    when(() => guestSupabase.functions).thenReturn(guestFunctions);
    when(() => guestAuth.currentSession).thenReturn(null);
    when(() => guestAuth.onAuthStateChange)
        .thenAnswer((_) => const Stream.empty());
    when(
      () => guestFunctions.invoke('booking-command', body: any(named: 'body')),
    ).thenAnswer(
      (_) async => FunctionResponse(
        status: 200,
        data: {
          'request_id': '00000000-0000-4000-8000-000000000001',
          'entity_id': '00000000-0000-4000-8000-000000000002',
          'state': 'PREVIEW',
          'version': 1,
          'next_action': null,
          'audit_event_id': '00000000-0000-4000-8000-000000000003',
        },
      ),
    );
    final guestContainer = ProviderContainer(
      overrides: [
        supabaseClientProvider.overrideWithValue(guestSupabase),
        commandIdempotencyStoreProvider.overrideWithValue(_Store()),
      ],
    );
    addTearDown(guestContainer.dispose);

    final preview = await guestContainer
        .read(commandClientProvider)
        .send('booking.preview', const {}, intentId: 'guest-preview');
    expect(preview.isSuccess, isTrue);

    final denied = await guestContainer
        .read(commandClientProvider)
        .send('booking.request', const {}, intentId: 'guest-request');
    expect(denied.isSuccess, isFalse);
    expect(denied.error?.code, 'UNAUTHENTICATED');
  });
}
