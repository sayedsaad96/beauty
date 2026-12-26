import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:beauty/core/env/env.dart';
import 'package:beauty/core/env/env_provider.dart';
import 'package:beauty/features/brand_settings/data/brand_settings_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _StubHttpClient implements HttpClient {
  _StubHttpClient(this.handler);
  final Future<({int status, String body})> Function(Uri uri) handler;
  final List<Uri> seenUris = [];

  @override
  Future<HttpClientRequest> openUrl(String method, Uri url) async {
    seenUris.add(url);
    return _StubRequest(url, handler);
  }

  @override
  void close({bool force = false}) {}

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _StubRequest implements HttpClientRequest {
  _StubRequest(this.uri, this.handler);
  @override
  final Uri uri;
  final Future<({int status, String body})> Function(Uri uri) handler;
  @override
  final HttpHeaders headers = _StubHeaders();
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
    final res = await handler(uri);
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
  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {}
  @override
  void add(String name, Object value, {bool preserveHeaderCase = false}) {}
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

class _FakeBrandHttpOverrides extends HttpOverrides {
  _FakeBrandHttpOverrides(this.client);
  final HttpClient client;
  @override
  HttpClient createHttpClient(SecurityContext? context) => client;
}

void main() {
  test('BrandSettingsRepository queries share_path on v_public_brands and builds URL', () async {
    String? sharePath = '/b/token-abc';
    final requests = <Uri>[];
    final client = _StubHttpClient((uri) async {
      requests.add(uri);
      if (uri.path.endsWith('/brands')) {
        return (
          status: 200,
          body: jsonEncode({
            'id': 'br-1',
            'name': 'سارة',
            'slug': 'sara',
            'brand_type': 'MAKEUP_ARTIST',
            'brand_status': 'PUBLISHED',
            'trust_status': 'ACTIVE',
            'version': 2,
          }),
        );
      }
      if (uri.path.endsWith('/policies')) {
        return (status: 200, body: jsonEncode(const []));
      }
      if (uri.path.endsWith('/v_public_brands')) {
        expect(uri.queryParameters['select'], 'share_path');
        return (
          status: 200,
          body: jsonEncode(
            sharePath == null
                ? const []
                : [
                    {'share_path': sharePath},
                  ],
          ),
        );
      }
      return (status: 200, body: '[]');
    });

    final prevOverrides = HttpOverrides.current;
    HttpOverrides.global = _FakeBrandHttpOverrides(client);
    addTearDown(() => HttpOverrides.global = prevOverrides);

    final sb = SupabaseClient(
      'https://example.supabase.co',
      'anon-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );
    addTearDown(sb.dispose);

    final container = ProviderContainer(
      overrides: [
        envProvider.overrideWithValue(
          const Env(
            supabaseUrl: 'https://example.supabase.co',
            supabasePublishableKey: 'anon-key',
            functionsUrl: 'https://example.supabase.co/functions/v1',
            flavor: 'staging',
            linkDomain: 'links.beauty.eg',
          ),
        ),
        brandSettingsRepositoryProvider.overrideWith(
          (ref) => SupabaseBrandSettingsRepository(sb, ref),
        ),
      ],
    );
    addTearDown(container.dispose);

    final published = await container
        .read(brandSettingsRepositoryProvider)
        .fetchSettings('br-1');
    expect(published.shareUrl, 'https://links.beauty.eg/b/token-abc');

    sharePath = null;
    final unpublished = await container
        .read(brandSettingsRepositoryProvider)
        .fetchSettings('br-1');
    expect(unpublished.shareUrl, isNull);
    expect(
      requests.any(
        (u) =>
            u.path.endsWith('/v_public_brands') &&
            u.queryParameters['select'] == 'share_path',
      ),
      isTrue,
    );
  });
}
