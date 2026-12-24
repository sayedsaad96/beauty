import 'package:beauty/core/env/env_provider.dart';
import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/legacy.dart';

/// Public settings are advisory UI hints, never authorization decisions.
class PublicSettings {
  const PublicSettings({required this.flags, required this.config});
  const PublicSettings.empty() : flags = const {}, config = const {};

  final Map<String, bool> flags;
  final Map<String, Object?> config;
  bool isEnabled(String key) => flags[key] == true;
}

class FeatureFlagsCache extends ChangeNotifier {
  FeatureFlagsCache({required this.load, DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final Future<PublicSettings> Function() load;
  final DateTime Function() _now;
  PublicSettings value = const PublicSettings.empty();
  DateTime? _loadedAt;
  Future<void>? _pending;
  bool _disposed = false;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  Future<void> refresh() {
    final loadedAt = _loadedAt;
    if (loadedAt != null &&
        _now().difference(loadedAt) < const Duration(minutes: 10) &&
        !_now().isBefore(loadedAt)) {
      return Future.value();
    }
    return _pending ??= _refresh().whenComplete(() => _pending = null);
  }

  Future<void> _refresh() async {
    try {
      value = await load();
      _loadedAt = _now();
      if (!_disposed) notifyListeners();
    } catch (_) {
      // Keep the last successful snapshot and retry on the next resume.
    }
  }
}

final featureFlagsProvider = ChangeNotifierProvider<FeatureFlagsCache>((ref) {
  final environment = ref.watch(envProvider).flavor;
  final cache = FeatureFlagsCache(
    load: () async {
      final client = ref.read(supabaseClientProvider);
      final flags = await client
          .from('v_public_flags')
          .select('key, enabled')
          .eq('environment', environment);
      final config = await client.from('v_public_config').select('key, value');
      return PublicSettings(
        flags: {
          for (final row in flags) row['key'] as String: row['enabled'] == true,
        },
        config: {for (final row in config) row['key'] as String: row['value']},
      );
    },
  );

  return cache;
});
