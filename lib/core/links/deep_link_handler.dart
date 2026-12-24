import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:beauty/core/env/env_provider.dart';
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
  Future<void> touchShareAttribution(String token);
}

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
    return ShareResolveOutcome(
      state: v.state,
      entityId: v.entityId,
      attributionToken: v.nextAction,
    );
  }

  @override
  Future<void> touchShareAttribution(String token) async {
    try {
      await _ref.read(commandClientProvider).send('attribution.touch', {
        'kind': 'SHARE_LINK',
        'token': token,
      }, intentId: _uuid.v4());
    } catch (_) {
      // Non-blocking attribution touch.
    }
  }
}

class DeepLinkHandler {
  DeepLinkHandler({
    required this.linkDomain,
    required this.client,
    this.onNavigate,
  });

  final String linkDomain;
  final ShareLinkClient client;
  final void Function(String location)? onNavigate;
  StreamSubscription<Uri>? _sub;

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
    final dest = mapResolvedLink(
      link: parsed,
      serverState: outcome.state,
      entityId: outcome.entityId,
      returnTo: uri.toString(),
      attributionToken: outcome.attributionToken,
    );
    if (dest.status == DeepLinkRouteStatus.publicBrand ||
        dest.status == DeepLinkRouteStatus.publicLook) {
      await client.touchShareAttribution(parsed.token);
    }
    onNavigate?.call(dest.location);
    return dest;
  }

  Future<void> attachAppLinks(AppLinks appLinks) async {
    final initial = await appLinks.getInitialLink();
    if (initial != null) await handleUri(initial);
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
  final handler = DeepLinkHandler(linkDomain: env.linkDomain, client: client);
  ref.onDispose(handler.dispose);
  return handler;
});
