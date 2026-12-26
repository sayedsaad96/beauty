import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:beauty/features/account/preferences/data/preferences_repository.dart';
import 'package:beauty/features/legal/data/legal_documents_repository.dart';
import 'package:beauty/features/legal/domain/legal_document.dart';
import 'package:beauty/features/model/onboarding/data/model_onboarding_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class _FakeLegalRepo implements LegalDocumentsRepository {
  _FakeLegalRepo({this.doc, this.error});
  final LegalDocument? doc;
  final Object? error;
  LegalDocType? lastType;
  String? lastLocale;

  @override
  Future<LegalDocument?> fetchLatestDocument(
    LegalDocType docType, {
    String locale = 'ar',
  }) async {
    lastType = docType;
    lastLocale = locale;
    if (error != null) throw error!;
    return doc;
  }

  @override
  Future<OnboardingLegalBundle?> fetchLatestOnboardingDocuments({
    String locale = 'ar',
  }) async => null;
}

class _StubHttpClient implements HttpClient {
  _StubHttpClient(this.handler);
  final Future<({int status, String body})> Function(Uri uri) handler;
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

class _FakeHttpOverrides extends HttpOverrides {
  _FakeHttpOverrides(this.client);
  final HttpClient client;
  @override
  HttpClient createHttpClient(SecurityContext? context) => client;
}

void main() {
  test('ModelOnboardingRepository delegates collaboration terms lookup to LegalDocumentsRepository', () async {
    final legalRepo = _FakeLegalRepo(
      doc: LegalDocument(
        id: 'doc-collab-1',
        docType: LegalDocType.collaborationTerms,
        version: 3,
        locale: 'ar',
        bodyMd: 'شروط التعاون',
        publishedAt: DateTime.utc(2026, 12, 1),
      ),
    );
    final sb = SupabaseClient(
      'https://example.supabase.co',
      'anon-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );
    addTearDown(sb.dispose);
    final container = ProviderContainer(
      overrides: [
        legalDocumentsRepositoryProvider.overrideWithValue(legalRepo),
        modelOnboardingRepositoryProvider.overrideWith(
          (ref) => SupabaseModelOnboardingRepository(sb, ref),
        ),
      ],
    );
    addTearDown(container.dispose);

    final id = await container
        .read(modelOnboardingRepositoryProvider)
        .fetchActiveCollabTermsDocumentId(locale: 'ar');
    expect(id, 'doc-collab-1');
    expect(legalRepo.lastType, LegalDocType.collaborationTerms);
    expect(legalRepo.lastLocale, 'ar');
  });

  test('PreferencesRepository keeps analyticsEnabled=true when privacy document fetch fails', () async {
    final legalRepo = _FakeLegalRepo(error: StateError('legal doc missing'));
    final http = _StubHttpClient((uri) async {
      if (uri.path.endsWith('/engagement_preferences')) {
        return (
          status: 200,
          body: jsonEncode({
            'version': 2,
            'collaboration_operational': true,
            'rebook_reminders_opt_in': false,
            'marketing_opt_in': false,
          }),
        );
      }
      if (uri.path.endsWith('/user_consents')) {
        return (
          status: 200,
          body: jsonEncode([
            {'granted': true, 'revoked_at': null},
          ]),
        );
      }
      return (status: 404, body: '[]');
    });
    final prevOverrides = HttpOverrides.current;
    HttpOverrides.global = _FakeHttpOverrides(http);
    addTearDown(() => HttpOverrides.global = prevOverrides);

    final sb = SupabaseClient(
      'https://example.supabase.co',
      'anon-key',
      authOptions: const AuthClientOptions(autoRefreshToken: false),
    );
    addTearDown(sb.dispose);
    final container = ProviderContainer(
      overrides: [
        legalDocumentsRepositoryProvider.overrideWithValue(legalRepo),
        preferencesRepositoryProvider.overrideWith(
          (ref) => SupabasePreferencesRepository(sb, ref),
        ),
      ],
    );
    addTearDown(container.dispose);

    final prefs = await container
        .read(preferencesRepositoryProvider)
        .fetchPreferences(locale: 'ar');
    expect(legalRepo.lastType, LegalDocType.privacy);
    expect(prefs.privacyDocLoadFailed, isTrue);
    expect(prefs.privacyDocId, isNull);
    expect(prefs.analyticsEnabled, isTrue);
  });
}
