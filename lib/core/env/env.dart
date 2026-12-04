class Env {
  const Env({
    required this.supabaseUrl,
    required this.supabasePublishableKey,
    required this.functionsUrl,
    required this.flavor,
    required this.linkDomain,
  });

  factory Env.fromEnvironment({required String expectedFlavor}) {
    const env = Env(
      supabaseUrl: String.fromEnvironment('SUPABASE_URL'),
      supabasePublishableKey: String.fromEnvironment(
        'SUPABASE_PUBLISHABLE_KEY',
      ),
      functionsUrl: String.fromEnvironment('FUNCTIONS_URL'),
      flavor: String.fromEnvironment('FLAVOR'),
      linkDomain: String.fromEnvironment('LINK_DOMAIN'),
    );
    final values = {
      'SUPABASE_URL': env.supabaseUrl,
      'SUPABASE_PUBLISHABLE_KEY': env.supabasePublishableKey,
      'FUNCTIONS_URL': env.functionsUrl,
      'FLAVOR': env.flavor,
      'LINK_DOMAIN': env.linkDomain,
    };
    final missing = values.entries
        .where((entry) => entry.value.trim().isEmpty)
        .map((entry) => entry.key)
        .toList();
    if (missing.isNotEmpty) {
      throw StateError(
        'Missing required environment values: ${missing.join(', ')}',
      );
    }
    if (env.flavor != expectedFlavor) {
      throw StateError('FLAVOR must be $expectedFlavor for this entrypoint.');
    }
    return env;
  }

  final String supabaseUrl;
  final String supabasePublishableKey;
  final String functionsUrl;
  final String flavor;
  final String linkDomain;
}
