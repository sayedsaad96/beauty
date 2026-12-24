import 'package:beauty/core/perf/device_profile.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('standard profile enables decorative effects when motion allowed', () {
    const profile = DevicePerformanceProfile.standard();
    expect(profile.isLowEnd, isFalse);
    expect(profile.allowKenBurns(disableAnimations: false), isTrue);
    expect(profile.allowGrainOverlay(disableAnimations: false), isTrue);
    expect(profile.allowBackdropBlur(disableAnimations: false), isTrue);
    expect(profile.allowDecorativeEffects(disableAnimations: true), isFalse);
  });

  test(
    'low-end profile disables heavy effects and applies tighter cache caps',
    () {
      final profile = DevicePerformanceProfile.resolve(totalRamMb: 2048);
      expect(profile.isLowEnd, isTrue);
      expect(profile.allowKenBurns(disableAnimations: false), isFalse);
      expect(profile.allowGrainOverlay(disableAnimations: false), isFalse);
      expect(profile.allowBackdropBlur(disableAnimations: false), isFalse);

      final cache = ImageCache();
      profile.applyImageCacheLimits(cache);
      expect(cache.maximumSize, 60);
      expect(cache.maximumSizeBytes, 24 * 1024 * 1024);
    },
  );

  test('reduced-motion accessibility preference forces low-end tier', () {
    final profile = DevicePerformanceProfile.resolve(
      totalRamMb: 8192,
      disableAnimations: true,
    );
    expect(profile.isLowEnd, isTrue);
  });
}
