import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:beauty/features/account/recovery/data/ownership_recovery_repository.dart';
import 'package:beauty/features/verification/data/verification_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

String _fakeJwt(String sub) {
  final header = base64Url.encode(utf8.encode('{"alg":"HS256","typ":"JWT"}'));
  final exp =
      DateTime.now().add(const Duration(hours: 2)).millisecondsSinceEpoch ~/
      1000;
  final payload = base64Url.encode(
    utf8.encode('{"sub":"$sub","role":"authenticated","exp":$exp}'),
  );
  return '$header.$payload.sig';
}

class _StubHttpClient implements HttpClient {
  _StubHttpClient(this.handler);
  final Future<({int status, String body})> Function(Uri uri, String? auth)
  handler;
  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async =>
      _StubRequest(url, handler);
  @override
  void close({bool force = false}) {}
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _StubRequest implements HttpClientRequest {
  _StubRequest(this.uri, this.handler);
  @override
  final Uri uri;
  final Future<({int status, String body})> Function(Uri uri, String? auth)
  handler;
  @override
  final _StubHeaders headers = _StubHeaders();
  @override
  bool followRedirects = true;
  @override
  int maxRedirects = 5;
  @override
  int contentLength = -1;
  @override
  bool persistentConnection = true;
  @override
  bool bufferOutput = true;
  @override
  Future<HttpClientResponse> close() async {
    final res = await handler(uri, headers.values['authorization']);
    return _StubResponse(res.status, res.body);
  }

  @override
  void add(List<int> data) {}
  @override
  Future<dynamic> addStream(Stream<List<int>> stream) async {
    await stream.drain<void>();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _StubHeaders implements HttpHeaders {
  final Map<String, String> values = {};
  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) =>
      values[name.toLowerCase()] = value.toString();
  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) =>
      values[name.toLowerCase()] = value.toString();
  @override
  void forEach(void Function(String name, List<String> values) action) {}
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

class _StubResponse extends Stream<List<int>> implements HttpClientResponse {
  _StubResponse(this.statusCode, String body) : _bytes = utf8.encode(body);
  @override
  final int statusCode;
  final List<int> _bytes;
  @override
  HttpHeaders get headers => _StubHeaders();
  @override
  int get contentLength => _bytes.length;
  @override
  HttpClientResponseCompressionState get compressionState =>
      HttpClientResponseCompressionState.notCompressed;
  @override
  bool get isRedirect => false;
  @override
  bool get persistentConnection => false;
  @override
  String get reasonPhrase => 'OK';
  @override
  List<RedirectInfo> get redirects => const [];
  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int>)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) => Stream<List<int>>.value(_bytes).listen(
    onData,
    onError: onError,
    onDone: onDone,
    cancelOnError: cancelOnError,
  );
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpOverrides extends HttpOverrides {
  _FakeHttpOverrides(this.client);
  final HttpClient client;
  @override
  HttpClient createHttpClient(SecurityContext? context) => client;
}

void main() {
  test('VerificationRepository and OwnershipRecoveryRepository query narrow views per account', () async {
    final tokenA = _fakeJwt('user-a');
    final tokenB = _fakeJwt('user-b');
    final seenPaths = <String>[];
    final http = _StubHttpClient((uri, auth) async {
      seenPaths.add(uri.path);
      final isA = auth == 'Bearer $tokenA';
      if (uri.path.endsWith('/v_my_verification_status')) {
        return (
          status: 200,
          body: jsonEncode([
            {
              'result': isA ? 'PASSED' : 'FAILED',
              'expires_at': '2027-01-01T00:00:00Z',
            },
          ]),
        );
      }
      if (uri.path.endsWith('/token')) {
        final isA = auth == 'Bearer $tokenA';
        final tok = isA ? tokenA : tokenB;
        final sub = isA ? 'user-a' : 'user-b';
        return (
          status: 200,
          body: jsonEncode({
            'access_token': tok,
            'token_type': 'bearer',
            'expires_in': 7200,
            'refresh_token': tok,
            'user': {
              'id': sub,
              'aud': 'authenticated',
              'role': 'authenticated',
              'app_metadata': <String, dynamic>{},
              'user_metadata': <String, dynamic>{},
              'created_at': '2026-12-26T00:00:00Z',
            },
          }),
        );
      }
      if (uri.path.endsWith('/v_my_ownership_recovery_requests')) {
        return (
          status: 200,
          body: jsonEncode([
            {
              'id': isA ? 'rec-a' : 'rec-b',
              'brand_id': 'br-1',
              'status': isA ? 'SUBMITTED' : 'IN_REVIEW',
              'created_at': '2026-12-26T00:00:00Z',
            },
          ]),
        );
      }
      return (status: 404, body: '[]');
    });

    final prevOverrides = HttpOverrides.current;
    HttpOverrides.global = _FakeHttpOverrides(http);
    addTearDown(() => HttpOverrides.global = prevOverrides);

    final sbA = SupabaseClient(
      'https://example.supabase.co',
      'anon-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      headers: {'Authorization': 'Bearer $tokenA'},
    );
    final sbB = SupabaseClient(
      'https://example.supabase.co',
      'anon-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
      headers: {'Authorization': 'Bearer $tokenB'},
    );
    addTearDown(sbA.dispose);
    addTearDown(sbB.dispose);
    await sbA.auth.recoverSession(
      jsonEncode({
        'access_token': tokenA,
        'token_type': 'bearer',
        'expires_in': 7200,
        'expires_at':
            DateTime.now()
                .add(const Duration(hours: 2))
                .millisecondsSinceEpoch ~/
            1000,
        'refresh_token': tokenA,
        'user': {
          'id': 'user-a',
          'aud': 'authenticated',
          'role': 'authenticated',
          'app_metadata': <String, dynamic>{},
          'user_metadata': <String, dynamic>{},
          'created_at': '2026-12-26T00:00:00Z',
        },
      }),
    );
    await sbB.auth.recoverSession(
      jsonEncode({
        'access_token': tokenB,
        'token_type': 'bearer',
        'expires_in': 7200,
        'expires_at':
            DateTime.now()
                .add(const Duration(hours: 2))
                .millisecondsSinceEpoch ~/
            1000,
        'refresh_token': tokenB,
        'user': {
          'id': 'user-b',
          'aud': 'authenticated',
          'role': 'authenticated',
          'app_metadata': <String, dynamic>{},
          'user_metadata': <String, dynamic>{},
          'created_at': '2026-12-26T00:00:00Z',
        },
      }),
    );

    final cA = ProviderContainer(
      overrides: [
        verificationRepositoryProvider.overrideWith(
          (ref) => SupabaseVerificationRepository(sbA, ref),
        ),
        ownershipRecoveryRepositoryProvider.overrideWith(
          (ref) => SupabaseOwnershipRecoveryRepository(sbA, ref),
        ),
      ],
    );
    final cB = ProviderContainer(
      overrides: [
        verificationRepositoryProvider.overrideWith(
          (ref) => SupabaseVerificationRepository(sbB, ref),
        ),
        ownershipRecoveryRepositoryProvider.overrideWith(
          (ref) => SupabaseOwnershipRecoveryRepository(sbB, ref),
        ),
      ],
    );
    addTearDown(cA.dispose);
    addTearDown(cB.dispose);

    final vA = await cA
        .read(verificationRepositoryProvider)
        .fetchLatestStatus();
    final vB = await cB
        .read(verificationRepositoryProvider)
        .fetchLatestStatus();
    expect(vA?.result, 'PASSED');
    expect(vB?.result, 'FAILED');

    final rA = await cA
        .read(ownershipRecoveryRepositoryProvider)
        .fetchMyRequests();
    final rB = await cB
        .read(ownershipRecoveryRepositoryProvider)
        .fetchMyRequests();
    expect(rA.single.id, 'rec-a');
    expect(rA.single.status, 'SUBMITTED');
    expect(rB.single.id, 'rec-b');
    expect(rB.single.status, 'IN_REVIEW');

    expect(seenPaths.any((p) => p.endsWith('/verification_checks')), isFalse);
    expect(
      seenPaths.any((p) => p.endsWith('/brand_ownership_recovery_requests')),
      isFalse,
    );
  });
}
