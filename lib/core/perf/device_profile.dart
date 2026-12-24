import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

enum DevicePerformanceTier { standard, lowEnd }

/// Advisory runtime performance profile for low-end Android devices (NFR-13).
/// Disables non-essential decorative animations/effects and caps image cache memory.
class DevicePerformanceProfile {
  const DevicePerformanceProfile({
    required this.tier,
    required this.maxImageCacheEntries,
    required this.maxImageCacheBytes,
  });

  const DevicePerformanceProfile.standard()
    : tier = DevicePerformanceTier.standard,
      maxImageCacheEntries = 200,
      maxImageCacheBytes = 64 * 1024 * 1024;

  const DevicePerformanceProfile.lowEnd()
    : tier = DevicePerformanceTier.lowEnd,
      maxImageCacheEntries = 60,
      maxImageCacheBytes = 24 * 1024 * 1024;

  final DevicePerformanceTier tier;
  final int maxImageCacheEntries;
  final int maxImageCacheBytes;

  bool get isLowEnd => tier == DevicePerformanceTier.lowEnd;

  bool allowDecorativeEffects({required bool disableAnimations}) =>
      !isLowEnd && !disableAnimations;

  bool allowKenBurns({required bool disableAnimations}) =>
      allowDecorativeEffects(disableAnimations: disableAnimations);

  bool allowGrainOverlay({required bool disableAnimations}) =>
      allowDecorativeEffects(disableAnimations: disableAnimations);

  bool allowBackdropBlur({required bool disableAnimations}) =>
      allowDecorativeEffects(disableAnimations: disableAnimations);

  /// Derives a safe tier from available memory hints and accessibility flags.
  static DevicePerformanceProfile resolve({
    int? totalRamMb,
    bool disableAnimations = false,
  }) {
    if (disableAnimations || (totalRamMb != null && totalRamMb <= 3072)) {
      return const DevicePerformanceProfile.lowEnd();
    }
    return const DevicePerformanceProfile.standard();
  }

  /// Applies image cache limits to Flutter's global [ImageCache].
  void applyImageCacheLimits([ImageCache? cache]) {
    final target = cache ?? PaintingBinding.instance.imageCache;
    target.maximumSize = maxImageCacheEntries;
    target.maximumSizeBytes = maxImageCacheBytes;
  }
}

final deviceProfileProvider = Provider<DevicePerformanceProfile>(
  (ref) => const DevicePerformanceProfile.standard(),
);
