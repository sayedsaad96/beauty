import 'package:material_ui/material_ui.dart';

/// Spacing scale of design-system.md §3.
class BeautySpacing extends ThemeExtension<BeautySpacing> {
  const BeautySpacing();

  static const double space2 = 2;
  static const double space4 = 4;
  static const double space6 = 6;
  static const double space8 = 8;
  static const double space10 = 10;
  static const double space12 = 12;
  static const double space14 = 14;
  static const double space16 = 16;
  static const double space20 = 20;
  static const double space24 = 24;
  static const double space32 = 32;

  /// Screen gutter on Android.
  static const double gutter = space16;

  /// Card padding on Android.
  static const double cardPadding = space16;

  /// Minimum touch target; the visual size may be smaller.
  static const double minTouchTarget = 48;

  static BeautySpacing of(BuildContext context) {
    final spacing = Theme.of(context).extension<BeautySpacing>();
    if (spacing == null) {
      throw StateError('BeautySpacing is missing. Use AppTheme.light().');
    }
    return spacing;
  }

  EdgeInsets get gutterPadding => const EdgeInsets.all(gutter);

  EdgeInsets get cardPaddingInsets => const EdgeInsets.all(cardPadding);

  @override
  BeautySpacing copyWith() => const BeautySpacing();

  @override
  BeautySpacing lerp(covariant BeautySpacing? other, double t) => this;
}
