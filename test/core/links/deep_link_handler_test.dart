import 'dart:async';
import 'dart:convert';

import 'package:app_links/app_links.dart';
import 'package:beauty/core/links/attribution_token_store.dart';
import 'package:beauty/core/links/deep_link_handler.dart';
import 'package:beauty/core/links/link_resolver.dart';
import 'package:beauty/features/auth/domain/auth_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';

class _FakeAppLinks extends Mock implements AppLinks {}

class _InMemoryAttributionKv implements AttributionKeyValue {
  final Map<String, String> values = {};

  @override
  Future<void> delete(String key) async => values.remove(key);

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async => values[key] = value;
}

class _FakeShareClient implements ShareLinkClient {
  _FakeShareClient(this.outcome, {this.touchedToken});

  final ShareResolveOutcome? outcome;
  final String? touchedToken;
  final List<String> touchedTokens = [];

  @override
  Future<ShareResolveOutcome?> resolveToken(String token) async => outcome;

  @override
  Future<String?> touchShareAttribution(String token) async {
    touchedTokens.add(token);
    return touchedToken;
  }
}

void main() {
  const token = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';

  test('AT-03 public brand link routes to brand profile, stores signed SHARE_LINK token, and appends it to route', () async {
    final kv = _InMemoryAttributionKv();
    final store = AttributionTokenStore(storage: kv);
    final client = _FakeShareClient(
      const ShareResolveOutcome(
        state: 'PUBLIC',
        entityId: 'brand-1',
        attributionToken: 'hmac-1',
      ),
      touchedToken: 'signed-share-tok',
    );
    final handler = DeepLinkHandler(
      linkDomain: 'links.beauty.eg',
      client: client,
      attributionStore: store,
    );
    final dest = await handler.handleUri(
      Uri.parse('https://links.beauty.eg/b/$token'),
    );

    expect(dest?.status, DeepLinkRouteStatus.publicBrand);
    expect(
      dest?.location,
      '/brands/id/brand-1?fromShare=1&attributionToken=signed-share-tok',
    );
    expect(dest?.attributionToken, 'signed-share-tok');
    expect(client.touchedTokens, [token]);
    expect(await store.readForBrand('brand-1'), 'signed-share-tok');
  });

  test('AT-03 public look link routes to look detail with SHARE_LINK attribution token', () async {
    final client = _FakeShareClient(
      const ShareResolveOutcome(state: 'PUBLIC', entityId: 'look-1'),
      touchedToken: 'look-share-tok',
    );
    final handler = DeepLinkHandler(
      linkDomain: 'links.beauty.eg',
      client: client,
    );
    final dest = await handler.handleUri(
      Uri.parse('https://links.beauty.eg/l/$token'),
    );

    expect(dest?.status, DeepLinkRouteStatus.publicLook);
    expect(
      dest?.location,
      '/looks/look-1?fromShare=1&attributionToken=look-share-tok',
    );
    expect(client.touchedTokens, [token]);
  });

  test('AT-41 client opening restricted model link fails closed without model data', () async {
    final client = _FakeShareClient(
      const ShareResolveOutcome(state: 'NOT_ALLOWED'),
    );
    final handler = DeepLinkHandler(
      linkDomain: 'links.beauty.eg',
      client: client,
    );
    final dest = await handler.handleUri(
      Uri.parse('https://links.beauty.eg/m/$token'),
    );

    expect(dest?.status, DeepLinkRouteStatus.notAllowed);
    expect(dest?.location, contains('/restricted'));
    expect(dest?.entityId, isNull);
    expect(client.touchedTokens, isEmpty);
  });

  test('SIGN_IN_REQUIRED routes to phone auth with returnTo', () async {
    final client = _FakeShareClient(
      const ShareResolveOutcome(state: 'SIGN_IN_REQUIRED'),
    );
    final handler = DeepLinkHandler(
      linkDomain: 'links.beauty.eg',
      client: client,
    );
    final dest = await handler.handleUri(
      Uri.parse('https://links.beauty.eg/c/$token'),
    );

    expect(dest?.status, DeepLinkRouteStatus.signInRequired);
    expect(dest?.location, startsWith('/auth/phone?'));
    final returnTo = Uri.parse(dest!.location).queryParameters['returnTo'];
    expect(returnTo, isNotNull);
    expect(returnTo, startsWith('/links/open?'));
    expect(sanitizeReturnTo(returnTo), returnTo);
  });

  test('failed attribution.touch never leaks share.resolve nextAction JSON into booking route or store', () async {
    final kv = _InMemoryAttributionKv();
    final store = AttributionTokenStore(storage: kv);
    final client = _FakeShareClient(
      const ShareResolveOutcome(
        state: 'PUBLIC',
        entityId: 'brand-1',
        attributionToken: '{"target_type":"BRAND","target_id":"brand-1"}',
      ),
      touchedToken: null,
    );
    final handler = DeepLinkHandler(
      linkDomain: 'links.beauty.eg',
      client: client,
      attributionStore: store,
    );
    final dest = await handler.handleUri(
      Uri.parse('https://links.beauty.eg/b/$token'),
    );

    expect(dest?.status, DeepLinkRouteStatus.publicBrand);
    expect(dest?.location, '/brands/id/brand-1?fromShare=1');
    expect(dest?.attributionToken, isNull);
    expect(await store.readForBrand('brand-1'), isNull);
  });

  test('cold-start AttributionTokenStore save preserves existing brands and blocks SHARE_LINK downgrade to DISCOVERY', () async {
    final kv = _InMemoryAttributionKv();
    final now = DateTime.utc(2026, 12, 26, 10);
    kv.values[attributionStorageKey] = jsonEncode({
      'brand-a': {
        'brand_id': 'brand-a',
        'token': 'tok-share-a',
        'expires_at': now.add(const Duration(days: 5)).toIso8601String(),
        'source_kind': 'SHARE_LINK',
      },
    });
    final freshStore = AttributionTokenStore(storage: kv);
    await freshStore.save(
      brandId: 'brand-b',
      token: 'tok-disc-b',
      sourceKind: 'DISCOVERY',
      now: now,
    );
    await freshStore.save(
      brandId: 'brand-a',
      token: 'tok-disc-override',
      sourceKind: 'DISCOVERY',
      now: now,
    );

    expect(await freshStore.readForBrand('brand-a', now: now), 'tok-share-a');
    expect(await freshStore.readForBrand('brand-b', now: now), 'tok-disc-b');
    expect(
      await freshStore.hasShareAttributionForBrand('brand-a', now: now),
      isTrue,
    );
    expect(
      await freshStore.hasShareAttributionForBrand('brand-b', now: now),
      isFalse,
    );
  });

  test('buildShareUrl avoids duplicate /b//b/ and /l//l/ prefixes', () {
    expect(
      buildShareUrl(linkDomain: 'links.beauty.eg', sharePath: '/b/abc'),
      'https://links.beauty.eg/b/abc',
    );
    expect(
      buildShareUrl(
        linkDomain: 'links.beauty.eg',
        sharePath: '/l/xyz',
        defaultPrefix: '/l/',
      ),
      'https://links.beauty.eg/l/xyz',
    );
    expect(
      buildShareUrl(linkDomain: 'links.beauty.eg', sharePath: 'bare123'),
      'https://links.beauty.eg/b/bare123',
    );
    expect(buildShareUrl(linkDomain: 'links.beauty.eg', sharePath: ''), isNull);
  });

  test('AUTHORIZED casting link routes to casting screen', () async {
    final client = _FakeShareClient(
      const ShareResolveOutcome(state: 'AUTHORIZED', entityId: 'cast-1'),
    );
    final handler = DeepLinkHandler(
      linkDomain: 'links.beauty.eg',
      client: client,
    );
    final dest = await handler.handleUri(
      Uri.parse('https://links.beauty.eg/c/$token'),
    );

    expect(dest?.status, DeepLinkRouteStatus.authorizedCasting);
    expect(dest?.location, '/castings/cast-1');
  });

  test(
    'expired or unknown link returns notFound and stores no attribution token',
    () async {
      final store = AttributionTokenStore(storage: _InMemoryAttributionKv());
      final client = _FakeShareClient(null);
      final handler = DeepLinkHandler(
        linkDomain: 'links.beauty.eg',
        client: client,
        attributionStore: store,
      );
      final dest = await handler.handleUri(
        Uri.parse('beauty-dev://open/b/$token'),
      );

      expect(dest?.status, DeepLinkRouteStatus.notFound);
      expect(dest?.location, '/restricted?reason=notFound');
      expect(await store.readForBrand('brand-1'), isNull);
    },
  );

  test('attachAppLinks handles both cold-start initial URI and warm-start stream URIs', () async {
    final appLinks = _FakeAppLinks();
    final streamCtrl = StreamController<Uri>();
    when(() => appLinks.getInitialLink())
        .thenAnswer((_) async => Uri.parse('https://links.beauty.eg/b/$token'));
    when(() => appLinks.uriLinkStream).thenAnswer((_) => streamCtrl.stream);

    final navigated = <String>[];
    final store = AttributionTokenStore(storage: _InMemoryAttributionKv());
    final client = _FakeShareClient(
      const ShareResolveOutcome(state: 'PUBLIC', entityId: 'brand-1'),
      touchedToken: 'tok-cold-warm',
    );
    final handler = DeepLinkHandler(
      linkDomain: 'links.beauty.eg',
      client: client,
      attributionStore: store,
      onNavigate: navigated.add,
    );

    await handler.attachAppLinks(appLinks);
    streamCtrl.add(Uri.parse('https://links.beauty.eg/b/$token'));
    await Future<void>.delayed(Duration.zero);
    await handler.dispose();
    await streamCtrl.close();

    expect(navigated.length, 2);
    expect(
      navigated.first,
      '/brands/id/brand-1?fromShare=1&attributionToken=tok-cold-warm',
    );
    expect(
      navigated.last,
      '/brands/id/brand-1?fromShare=1&attributionToken=tok-cold-warm',
    );
    expect(await store.readForBrand('brand-1'), 'tok-cold-warm');
  });
}
