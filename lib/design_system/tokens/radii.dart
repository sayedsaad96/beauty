import 'package:material_ui/material_ui.dart';

/// Corner radii of design-system.md §3.
class BeautyRadii extends ThemeExtension<BeautyRadii> {
  const BeautyRadii();

  static const sm = BorderRadius.all(Radius.circular(8));
  static const md = BorderRadius.all(Radius.circular(12));
  static const lg = BorderRadius.all(Radius.circular(16));
  static const xl = BorderRadius.all(Radius.circular(24));
  static const sheet = BorderRadius.vertical(top: Radius.circular(30));
  static const pill = BorderRadius.all(Radius.circular(999));

  /// Bottom corners of the arch motif.
  static const double archBottom = 22;
  static const double archSmBottom = 14;

  /// Arched top (half of [width]) for imagery only.
  static BorderRadius arch(double width) => BorderRadius.vertical(
    top: Radius.circular(width / 2),
    bottom: const Radius.circular(archBottom),
  );

  /// Smaller arch for imagery only.
  static BorderRadius archSm(double width) => BorderRadius.vertical(
    top: Radius.circular(width / 2),
    bottom: const Radius.circular(archSmBottom),
  );

  static BeautyRadii of(BuildContext context) {
    final radii = Theme.of(context).extension<BeautyRadii>();
    if (radii == null) {
      throw StateError('BeautyRadii is missing. Use AppTheme.light().');
    }
    return radii;
  }

  @override
  BeautyRadii copyWith() => const BeautyRadii();

  @override
  BeautyRadii lerp(covariant BeautyRadii? other, double t) => this;
}
