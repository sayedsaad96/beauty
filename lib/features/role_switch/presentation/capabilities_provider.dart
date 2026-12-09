import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:beauty/features/role_switch/data/capabilities_repository.dart';
import 'package:beauty/features/role_switch/domain/capabilities.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Reads the signed-in user's server capabilities from `v_my_capabilities`.
final userCapabilitiesProvider = FutureProvider<UserCapabilities>((ref) async {
  try {
    ref.watch(supabaseAuthStateProvider);
  } catch (_) {
    // Supabase may not be initialized in isolated widget tests.
  }
  return ref.watch(capabilitiesRepositoryProvider).fetchCapabilities();
});

/// Locally persisted UX experience selection, always constrained to server
/// capabilities returned by `v_my_capabilities` (ADR-34).
final activeExperienceProvider =
    NotifierProvider<ActiveExperienceController, ActiveExperienceSelection>(
      ActiveExperienceController.new,
    );

class ActiveExperienceController extends Notifier<ActiveExperienceSelection> {
  ActiveExperienceSelection? _localPreference;
  bool _loadedFromDisk = false;

  @override
  ActiveExperienceSelection build() {
    final capabilities =
        ref.watch(userCapabilitiesProvider).asData?.value ??
        UserCapabilities.guest;
    if (!_loadedFromDisk) {
      _loadedFromDisk = true;
      _restoreFromDisk();
    }
    return capabilities.resolve(_localPreference);
  }

  Future<void> _restoreFromDisk() async {
    final saved = await ref.read(localExperienceStoreProvider).read();
    if (!ref.mounted || saved == null) return;
    _localPreference = saved;
    final capabilities =
        ref.read(userCapabilitiesProvider).asData?.value ??
        UserCapabilities.guest;
    state = capabilities.resolve(saved);
  }

  Future<bool> select(ActiveExperienceSelection selection) async {
    final capabilities =
        ref.read(userCapabilitiesProvider).asData?.value ??
        UserCapabilities.guest;
    if (!capabilities.supports(selection)) {
      return false;
    }
    _localPreference = selection;
    state = selection;
    await ref.read(localExperienceStoreProvider).write(selection);
    return true;
  }

  Future<void> clearLocal() async {
    _localPreference = null;
    await ref.read(localExperienceStoreProvider).clear();
    final capabilities =
        ref.read(userCapabilitiesProvider).asData?.value ??
        UserCapabilities.guest;
    state = capabilities.resolve(null);
  }
}
