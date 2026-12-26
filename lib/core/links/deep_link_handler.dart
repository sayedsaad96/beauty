import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:beauty/core/env/env_provider.dart';
import 'package:beauty/core/links/attribution_token_store.dart';
import 'package:beauty/core/links/link_resolver.dart';
import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';

class ShareResolveOutcome {
  const ShareResolveOutcome({
    required this.state,
    this.entityId,
    this.attributionToken,
  });

  final String state;
  final String? entityId;
  final String? attributionToken;
}

abstract interface class ShareLinkClient {
  Future<ShareResolveOutcome?> resolveToken(String token);
  Future<String?> touchShareAttribution(String token);
}

final appLinksProvider = Provider<AppLinks>((ref) => AppLinks());

final shareLinkClientProvider = Provider<ShareLinkClient>(
  (ref) => SupabaseShareLinkClient(ref),
);

class SupabaseShareLinkClient implements ShareLinkClient {
  SupabaseShareLinkClient(this._ref);

  final Ref _ref;
  final _uuid = const Uuid();

  @override
  Future<ShareResolveOutcome?> resolveToken(String token) async {
    final res = await _ref.read(commandClientProvider).send('share.resolve', {
      'token': token,
    }, intentId: _uuid.v4());
    if (!res.isSuccess) return null;
    final v = res.value!;
    // Never treat `share.resolve.nextAction` (JSON metadata) as an attribution token.
    return ShareResolveOutcome(state: v.state, entityId: v.entityId);
  }

  @override
  Future<String?> touchShareAttribution(String token) async {
    try {
      final res = await _ref.read(commandClientProvider).send(
        'attribution.touch',
        {'kind': 'SHARE_LINK', 'token': token},
        intentId: _uuid.v4(),
      );
      return res.isSuccess ? res.value?.nextAction : null;
    } catch (_) {
      // Non-blocking attribution touch.
      return null;
    }
  }
}

class DeepLinkHandler {
  DeepLinkHandler({
    required this.linkDomain,
    required this.client,
    this.attributionStore,
    this.onNavigate,
  });

  final String linkDomain;
  final ShareLinkClient client;
  final AttributionTokenStore? attributionStore;
  final void Function(String location)? onNavigate;
  StreamSubscription<Uri>? _sub;

  String _appendAttributionToken(String location, String token) {
    final uri = Uri.parse(location);
    final params = Map<String, String>.of(uri.queryParameters);
    params['attributionToken'] = token;
    return uri.replace(queryParameters: params).toString();
  }

  Future<DeepLinkDestination?> handleUri(Uri uri) async {
    final parsed = parseShareUri(uri, expectedHost: linkDomain);
    if (parsed == null) return null;
    final outcome = await client.resolveToken(parsed.token);
    if (outcome == null) {
      const dest = DeepLinkDestination(
        status: DeepLinkRouteStatus.notFound,
        location: '/restricted?reason=notFound',
      );
      onNavigate?.call(dest.location);
      return dest;
    }
    var dest = mapResolvedLink(
      link: parsed,
      serverState: outcome.state,
      entityId: outcome.entityId,
      returnTo: buildInternalLinkResumeLocation(parsed),
    );
    if (dest.status == DeepLinkRouteStatus.publicBrand ||
        dest.status == DeepLinkRouteStatus.publicLook) {
      final touchedToken = await client.touchShareAttribution(parsed.token);
      if (touchedToken != null && touchedToken.isNotEmpty) {
        if (dest.status == DeepLinkRouteStatus.publicBrand &&
            dest.entityId != null &&
            dest.entityId!.isNotEmpty) {
          await attributionStore?.save(
            brandId: dest.entityId!,
            token: touchedToken,
            sourceKind: 'SHARE_LINK',
          );
        }
        dest = DeepLinkDestination(
          status: dest.status,
          location: _appendAttributionToken(dest.location, touchedToken),
          entityId: dest.entityId,
          attributionToken: touchedToken,
        );
      }
    }
    onNavigate?.call(dest.location);
    return dest;
  }

  Future<void> attachAppLinks(AppLinks appLinks) async {
    try {
      final initial = await appLinks.getInitialLink();
      if (initial != null) await handleUri(initial);
    } catch (_) {
      // Ignore unavailable initial link channel on unsupported environments.
    }
    await _sub?.cancel();
    _sub = appLinks.uriLinkStream.listen((uri) {
      unawaited(handleUri(uri));
    });
  }

  Future<void> dispose() async {
    await _sub?.cancel();
    _sub = null;
  }
}

final deepLinkHandlerProvider = Provider<DeepLinkHandler>((ref) {
  final env = ref.watch(envProvider);
  final client = ref.watch(shareLinkClientProvider);
  final attributionStore = ref.watch(attributionTokenStoreProvider);
  final handler = DeepLinkHandler(
    linkDomain: env.linkDomain,
    client: client,
    attributionStore: attributionStore,
  );
  ref.onDispose(handler.dispose);
  return handler;
});
