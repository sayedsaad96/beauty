import 'package:beauty/core/links/deep_link_handler.dart';
import 'package:beauty/core/links/link_resolver.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeShareClient implements ShareLinkClient {
  _FakeShareClient(this.outcome);

  final ShareResolveOutcome? outcome;
  final List<String> touchedTokens = [];

  @override
  Future<ShareResolveOutcome?> resolveToken(String token) async => outcome;

  @override
  Future<void> touchShareAttribution(String token) async {
    touchedTokens.add(token);
  }
}

void main() {
  const token = 'aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa';

  test('AT-03 public brand link routes to brand profile and records SHARE_LINK touch', () async {
    final client = _FakeShareClient(
      const ShareResolveOutcome(
        state: 'PUBLIC',
        entityId: 'brand-1',
        attributionToken: 'hmac-1',
      ),
    );
    final handler = DeepLinkHandler(
      linkDomain: 'links.beauty.eg',
      client: client,
    );
    final dest = await handler.handleUri(
      Uri.parse('https://links.beauty.eg/b/$token'),
    );

    expect(dest?.status, DeepLinkRouteStatus.publicBrand);
    expect(dest?.location, '/brands/id/brand-1?fromShare=1');
    expect(client.touchedTokens, [token]);
  });

  test(
    'AT-03 public look link routes to look detail and records SHARE_LINK touch',
    () async {
      final client = _FakeShareClient(
        const ShareResolveOutcome(state: 'PUBLIC', entityId: 'look-1'),
      );
      final handler = DeepLinkHandler(
        linkDomain: 'links.beauty.eg',
        client: client,
      );
      final dest = await handler.handleUri(
        Uri.parse('https://links.beauty.eg/l/$token'),
      );

      expect(dest?.status, DeepLinkRouteStatus.publicLook);
      expect(dest?.location, '/looks/look-1?fromShare=1');
      expect(client.touchedTokens, [token]);
    },
  );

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

  test('dev custom scheme parses and unknown link returns notFound', () async {
    final client = _FakeShareClient(null);
    final handler = DeepLinkHandler(
      linkDomain: 'links.beauty.eg',
      client: client,
    );
    final dest = await handler.handleUri(
      Uri.parse('beauty-dev://open/b/$token'),
    );

    expect(dest?.status, DeepLinkRouteStatus.notFound);
  });
}
