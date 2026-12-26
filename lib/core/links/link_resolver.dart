enum DeepLinkKind {
  brand('b'),
  look('l'),
  model('m'),
  casting('c');

  const DeepLinkKind(this.pathPrefix);
  final String pathPrefix;
}

/// Composes a canonical HTTPS share URL from a domain and a SQL `share_path`
/// (which may already start with `/b/` or `/l/` or be a bare token).
String? buildShareUrl({
  required String linkDomain,
  String? sharePath,
  String defaultPrefix = '/b/',
}) {
  final trimmed = sharePath?.trim();
  if (trimmed == null || trimmed.isEmpty) return null;
  if (trimmed.startsWith('https://') || trimmed.startsWith('http://')) {
    return trimmed;
  }
  final domain = linkDomain.trim();
  if (domain.isEmpty) return null;
  if (trimmed.startsWith('/')) {
    return 'https://$domain$trimmed';
  }
  final prefix = defaultPrefix.endsWith('/')
      ? defaultPrefix
      : '$defaultPrefix/';
  final normalizedPrefix = prefix.startsWith('/') ? prefix : '/$prefix';
  return 'https://$domain$normalizedPrefix$trimmed';
}

/// Builds an in-app return path for `SIGN_IN_REQUIRED` share links so
/// `sanitizeReturnTo` accepts it and re-resolves authorization after sign-in.
String buildInternalLinkResumeLocation(ParsedShareLink link) => Uri(
  path: '/links/open',
  queryParameters: {'kind': link.kind.pathPrefix, 'token': link.token},
).toString();

class ParsedShareLink {
  const ParsedShareLink({required this.kind, required this.token});

  final DeepLinkKind kind;
  final String token;
}

/// Parses `https://<domain>/{b|l|m|c}/{token}` or `beauty-dev://open/{b|l|m|c}/{token}`.
ParsedShareLink? parseShareUri(Uri uri, {required String expectedHost}) {
  final isHttpsMatch =
      uri.scheme == 'https' &&
      uri.host.toLowerCase() == expectedHost.toLowerCase();
  final isDevCustomScheme = uri.scheme == 'beauty-dev' && uri.host == 'open';
  if (!isHttpsMatch && !isDevCustomScheme) return null;

  final segments = uri.pathSegments.where((s) => s.isNotEmpty).toList();
  if (segments.length != 2) return null;
  final kind = switch (segments[0]) {
    'b' => DeepLinkKind.brand,
    'l' => DeepLinkKind.look,
    'm' => DeepLinkKind.model,
    'c' => DeepLinkKind.casting,
    _ => null,
  };
  if (kind == null) return null;
  final token = segments[1].trim();
  if (token.isEmpty) return null;
  return ParsedShareLink(kind: kind, token: token);
}

enum DeepLinkRouteStatus {
  publicBrand,
  publicLook,
  authorizedModel,
  authorizedCasting,
  signInRequired,
  notAllowed,
  notFound,
}

class DeepLinkDestination {
  const DeepLinkDestination({
    required this.status,
    required this.location,
    this.entityId,
    this.attributionToken,
  });

  final DeepLinkRouteStatus status;
  final String location;
  final String? entityId;
  final String? attributionToken;
}

/// Maps a server `share.resolve` state to a fail-closed app route.
DeepLinkDestination mapResolvedLink({
  required ParsedShareLink link,
  required String? serverState,
  required String? entityId,
  required String returnTo,
  String? attributionToken,
}) {
  return switch (serverState) {
    'PUBLIC' when entityId != null && entityId.isNotEmpty =>
      switch (link.kind) {
        DeepLinkKind.brand => DeepLinkDestination(
          status: DeepLinkRouteStatus.publicBrand,
          location: '/brands/id/$entityId?fromShare=1',
          entityId: entityId,
          attributionToken: attributionToken,
        ),
        DeepLinkKind.look => DeepLinkDestination(
          status: DeepLinkRouteStatus.publicLook,
          location: '/looks/$entityId?fromShare=1',
          entityId: entityId,
          attributionToken: attributionToken,
        ),
        DeepLinkKind.model || DeepLinkKind.casting => const DeepLinkDestination(
          status: DeepLinkRouteStatus.notAllowed,
          location: '/restricted?reason=restrictedNotAllowed',
        ),
      },
    'AUTHORIZED' when entityId != null && entityId.isNotEmpty =>
      switch (link.kind) {
        DeepLinkKind.model => DeepLinkDestination(
          status: DeepLinkRouteStatus.authorizedModel,
          location: '/models/$entityId',
          entityId: entityId,
        ),
        DeepLinkKind.casting => DeepLinkDestination(
          status: DeepLinkRouteStatus.authorizedCasting,
          location: '/castings/$entityId',
          entityId: entityId,
        ),
        DeepLinkKind.brand || DeepLinkKind.look => DeepLinkDestination(
          status: DeepLinkRouteStatus.publicBrand,
          location: '/brands/id/$entityId?fromShare=1',
          entityId: entityId,
          attributionToken: attributionToken,
        ),
      },
    'SIGN_IN_REQUIRED' => DeepLinkDestination(
      status: DeepLinkRouteStatus.signInRequired,
      location: Uri(
        path: '/auth/phone',
        queryParameters: {'returnTo': returnTo},
      ).toString(),
    ),
    'NOT_ALLOWED' => const DeepLinkDestination(
      status: DeepLinkRouteStatus.notAllowed,
      location: '/restricted?reason=restrictedNotAllowed',
    ),
    _ => const DeepLinkDestination(
      status: DeepLinkRouteStatus.notFound,
      location: '/restricted?reason=notFound',
    ),
  };
}
