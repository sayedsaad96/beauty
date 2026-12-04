import 'package:beauty/design_system/tokens/colors.dart';
import 'package:flutter/painting.dart' show Color, TextStyle;
import 'package:material_ui/material_ui.dart' show FontWeight, TextTheme;

/// Typography tokens of design-system.md §2.
///
/// [sans] covers Arabic and Latin text, [display] renders Arabic headings and
/// [wordmarkFamily] is Latin only.
abstract final class BeautyTypography {
  static const sans = 'IBMPlexSansArabic';
  static const display = 'Amiri';
  static const wordmarkFamily = 'CormorantGaramond';

  /// Smallest size of the scale.
  static const double minSize = 12;

  static const displaySmall = TextStyle(
    fontFamily: display,
    fontSize: 34,
    fontWeight: FontWeight.w700,
    height: 1.25,
    letterSpacing: 0,
    color: BeautyColors.onSurface,
  );
  static const headlineLarge = TextStyle(
    fontFamily: display,
    fontSize: 28,
    fontWeight: FontWeight.w700,
    height: 1.3,
    letterSpacing: 0,
    color: BeautyColors.onSurface,
  );
  static const headlineMedium = TextStyle(
    fontFamily: display,
    fontSize: 24,
    fontWeight: FontWeight.w700,
    height: 1.3,
    letterSpacing: 0,
    color: BeautyColors.onSurface,
  );
  static const headlineSmall = TextStyle(
    fontFamily: display,
    fontSize: 21,
    fontWeight: FontWeight.w700,
    height: 1.35,
    letterSpacing: 0,
    color: BeautyColors.onSurface,
  );
  static const titleLarge = TextStyle(
    fontFamily: sans,
    fontSize: 18,
    fontWeight: FontWeight.w600,
    height: 1.4,
    letterSpacing: 0,
    color: BeautyColors.onSurface,
  );
  static const titleMedium = TextStyle(
    fontFamily: sans,
    fontSize: 16,
    fontWeight: FontWeight.w600,
    height: 1.45,
    letterSpacing: 0,
    color: BeautyColors.onSurface,
  );
  static const titleSmall = TextStyle(
    fontFamily: sans,
    fontSize: 14,
    fontWeight: FontWeight.w600,
    height: 1.45,
    letterSpacing: 0,
    color: BeautyColors.onSurface,
  );
  static const bodyLarge = TextStyle(
    fontFamily: sans,
    fontSize: 16,
    fontWeight: FontWeight.w400,
    height: 1.6,
    letterSpacing: 0,
    color: BeautyColors.onSurface,
  );
  static const bodyMedium = TextStyle(
    fontFamily: sans,
    fontSize: 14,
    fontWeight: FontWeight.w400,
    height: 1.6,
    letterSpacing: 0,
    color: BeautyColors.onSurface,
  );
  static const bodySmall = TextStyle(
    fontFamily: sans,
    fontSize: 13,
    fontWeight: FontWeight.w400,
    height: 1.55,
    letterSpacing: 0,
    color: BeautyColors.onSurface,
  );
  static const labelLarge = TextStyle(
    fontFamily: sans,
    fontSize: 14,
    fontWeight: FontWeight.w500,
    height: 1.3,
    letterSpacing: 0,
    color: BeautyColors.onSurface,
  );
  static const labelMedium = TextStyle(
    fontFamily: sans,
    fontSize: 13,
    fontWeight: FontWeight.w500,
    height: 1.3,
    letterSpacing: 0,
    color: BeautyColors.onSurface,
  );
  static const labelSmall = TextStyle(
    fontFamily: sans,
    fontSize: 12,
    fontWeight: FontWeight.w500,
    height: 1.3,
    letterSpacing: 0,
    color: BeautyColors.onSurface,
  );

  /// The §2 scale in the `TextTheme` slots. The scale has no
  /// `displayLarge` or `displayMedium`, so both alias `displaySmall` and no
  /// off-scale size can be rendered.
  static const textTheme = TextTheme(
    displayLarge: displaySmall,
    displayMedium: displaySmall,
    displaySmall: displaySmall,
    headlineLarge: headlineLarge,
    headlineMedium: headlineMedium,
    headlineSmall: headlineSmall,
    titleLarge: titleLarge,
    titleMedium: titleMedium,
    titleSmall: titleSmall,
    bodyLarge: bodyLarge,
    bodyMedium: bodyMedium,
    bodySmall: bodySmall,
    labelLarge: labelLarge,
    labelMedium: labelMedium,
    labelSmall: labelSmall,
  );

  /// The same scale in [BeautyColors.onPrimary], for plum surfaces.
  static TextTheme get primaryTextTheme => textTheme.apply(
    bodyColor: BeautyColors.onPrimary,
    displayColor: BeautyColors.onPrimary,
  );

  /// Platform monospace, for identifiers and codes.
  static const mono = TextStyle(
    fontFamily: 'monospace',
    fontSize: 13,
    fontWeight: FontWeight.w500,
    letterSpacing: 0,
    color: BeautyColors.onSurface,
  );

  static const double wordmarkSm = 15;
  static const double wordmarkMd = 20;
  static const double wordmarkLg = 28;

  /// Letter spacing of the wordmark, in em.
  static const double wordmarkLetterSpacing = 0.22;

  /// Latin wordmark at [size]; never apply it to Arabic text.
  static TextStyle wordmark(double size, {Color? color}) => TextStyle(
    fontFamily: wordmarkFamily,
    fontSize: size,
    fontWeight: FontWeight.w600,
    letterSpacing: size * wordmarkLetterSpacing,
    color: color,
  );
}
