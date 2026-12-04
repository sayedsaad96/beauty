import 'package:flutter/painting.dart'
    show Alignment, Color, LinearGradient, RadialGradient;

/// Color tokens of `docs/design/design-system.md` §1.
///
/// Raw color values live in this file only. Feature code reads them through
/// `BeautyTokens.of(context)` or `Theme.of(context).colorScheme`.
abstract final class BeautyColors {
  static const primary = Color(0xFF2B2028);
  static const primaryContainer = Color(0xFF3D2E39);
  static const plumDeep = Color(0xFF221A20);
  static const onPrimary = Color(0xFFF7F3EF);
  static const champagne = Color(0xFFE8CDB8);
  static const surface = Color(0xFFF7F3EF);
  static const surfaceCard = Color(0xFFFFFFFF);
  static const surfaceMuted = Color(0xFFEDE5E0);
  static const surfaceAccent = Color(0xFFF4ECE5);
  static const onSurface = Color(0xFF262124);
  static const onSurfaceVariant = Color(0xFF6E6268);
  static const bronze = Color(0xFFAA8065);
  static const bronzeText = Color(0xFF86604A);
  static const rose = Color(0xFFB88489);
  static const roseStrong = Color(0xFF8D545A);
  static const roseSoft = Color(0xFFF3E7E8);
  static const divider = Color(0xFFDFD2CB);
  static const outline = Color(0xFF8F8288);
  static const placeholder = Color(0xFF74686E);
  static const success = Color(0xFF2C6650);
  static const successContainer = Color(0xFFE9F3EE);
  static const warning = Color(0xFF94601E);
  static const warningContainer = Color(0xFFFAF1E4);
  static const danger = Color(0xFF9B3737);
  static const dangerContainer = Color(0xFFFAEDED);
  static const disabledBg = Color(0xFFE9DFD9);
  static const disabledFg = Color(0xFF857A7F);

  /// Flat value of the secondary fill; [secondaryButton] is the gradient.
  static const secondary = bronzeText;
  static const onSecondary = Color(0xFFFFFFFF);
  static const secondaryGradientStart = Color(0xFF946B52);
  static const secondaryGradientEnd = Color(0xFF805B46);

  /// Lightest stop of the foil gradient.
  static const foilStop = Color(0xFFF3DCCB);

  /// [onSurface] at 50%, for sheets and dialogs.
  static const scrim = Color(0x80262124);

  /// Foil fill of the decorative wordmark.
  static const foil = LinearGradient(
    colors: [bronze, champagne, rose, foilStop, bronze],
    stops: [0, 0.28, 0.52, 0.72, 1],
    begin: Alignment(-1, -0.17),
    end: Alignment(1, 0.17),
  );

  /// Hairline divider, one pixel high.
  static const hairline = LinearGradient(
    colors: [Color(0x00AA8065), bronze, champagne, bronze, Color(0x00AA8065)],
    stops: [0, 0.2, 0.5, 0.8, 1],
  );

  /// Primary button fill.
  static const primaryButton = LinearGradient(
    colors: [primaryContainer, primary, plumDeep],
    stops: [0, 0.55, 1],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Secondary button fill, white text on top.
  static const secondaryButton = LinearGradient(
    colors: [secondaryGradientStart, secondaryGradientEnd],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Active navigation pill fill.
  static const navPill = LinearGradient(
    colors: [primaryContainer, primary],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  /// Warm studio-light bloom. Paint [bloomRose] first, then this one.
  static const bloomChampagne = RadialGradient(
    colors: [Color(0x59E8CDB8), Color(0x00E8CDB8)],
    stops: [0, 0.7],
    center: Alignment(0.6, -0.8),
    radius: 0.6,
  );
  static const bloomRose = RadialGradient(
    colors: [Color(0x38B88489), Color(0x00B88489)],
    stops: [0, 0.7],
    center: Alignment(-0.8, 0.8),
    radius: 0.5,
  );
}
