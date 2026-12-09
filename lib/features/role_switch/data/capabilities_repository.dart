import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:beauty/features/role_switch/domain/capabilities.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract interface class CapabilitiesRepository {
  Future<UserCapabilities> fetchCapabilities();
}

abstract interface class LocalExperienceStore {
  Future<ActiveExperienceSelection?> read();
  Future<void> write(ActiveExperienceSelection selection);
  Future<void> clear();
}

final capabilitiesRepositoryProvider = Provider<CapabilitiesRepository>((ref) {
  SupabaseClient? client;
  try {
    client = ref.watch(supabaseClientProvider);
  } catch (_) {
    client = null;
  }
  return SupabaseCapabilitiesRepository(client);
});

final localExperienceStoreProvider = Provider<LocalExperienceStore>(
  (ref) => const SharedPreferencesExperienceStore(),
);

final class SupabaseCapabilitiesRepository implements CapabilitiesRepository {
  const SupabaseCapabilitiesRepository(this._client);

  final SupabaseClient? _client;

  @override
  Future<UserCapabilities> fetchCapabilities() async {
    final client = _client;
    if (client == null || client.auth.currentSession == null) {
      return UserCapabilities.guest;
    }
    final row = await client
        .from('v_my_capabilities')
        .select('is_client, brand_memberships, is_model, is_admin')
        .maybeSingle();
    if (row == null) {
      return const UserCapabilities(isAuthenticated: true, isClient: true);
    }
    return UserCapabilities.fromRow(Map<String, dynamic>.from(row));
  }
}

final class SharedPreferencesExperienceStore implements LocalExperienceStore {
  const SharedPreferencesExperienceStore();

  static const _experienceKey = 'beauty.active_experience';
  static const _brandKey = 'beauty.active_brand_id';

  @override
  Future<ActiveExperienceSelection?> read() async {
    final prefs = await SharedPreferences.getInstance();
    final experience = AppExperience.fromStorageKey(
      prefs.getString(_experienceKey),
    );
    if (experience == null) return null;
    return ActiveExperienceSelection(
      experience,
      brandId: prefs.getString(_brandKey),
    );
  }

  @override
  Future<void> write(ActiveExperienceSelection selection) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_experienceKey, selection.experience.storageKey);
    if (selection.brandId != null) {
      await prefs.setString(_brandKey, selection.brandId!);
    } else {
      await prefs.remove(_brandKey);
    }
  }

  @override
  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_experienceKey);
    await prefs.remove(_brandKey);
  }
}
