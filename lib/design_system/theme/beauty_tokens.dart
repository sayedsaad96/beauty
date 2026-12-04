import 'dart:ui' show Color, lerpDouble;

import 'package:beauty/design_system/tokens/colors.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:material_ui/material_ui.dart';

/// Every color token of design-system.md §1 plus the gradients.
///
/// The names that [ColorScheme] also carries are read from it, so Material
/// widgets and design-system components always resolve the same value.
class BeautyTokens extends ThemeExtension<BeautyTokens> {
  const BeautyTokens({
    required this.colorScheme,
    this.plumDeep = BeautyColors.plumDeep,
    this.champagne = BeautyColors.champagne,
    this.surfaceCard = BeautyColors.surfaceCard,
    this.surfaceMuted = BeautyColors.surfaceMuted,
    this.surfaceAccent = BeautyColors.surfaceAccent,
    this.bronze = BeautyColors.bronze,
    this.bronzeText = BeautyColors.bronzeText,
    this.rose = BeautyColors.rose,
    this.roseStrong = BeautyColors.roseStrong,
    this.roseSoft = BeautyColors.roseSoft,
    this.divider = BeautyColors.divider,
    this.placeholder = BeautyColors.placeholder,
    this.success = BeautyColors.success,
    this.successContainer = BeautyColors.successContainer,
    this.warning = BeautyColors.warning,
    this.warningContainer = BeautyColors.warningContainer,
    this.danger = BeautyColors.danger,
    this.dangerContainer = BeautyColors.dangerContainer,
    this.disabledBg = BeautyColors.disabledBg,
    this.disabledFg = BeautyColors.disabledFg,
    this.grainOpacity = 0.07,
    this.focusRingColor = BeautyColors.bronzeText,
    this.focusRingWidth = 2,
    this.focusRingOffset = 2,
    this.foil = BeautyColors.foil,
    this.hairline = BeautyColors.hairline,
    this.primaryButtonGradient = BeautyColors.primaryButton,
    this.secondaryButtonGradient = BeautyColors.secondaryButton,
    this.navPillGradient = BeautyColors.navPill,
    this.bloomChampagne = BeautyColors.bloomChampagne,
    this.bloomRose = BeautyColors.bloomRose,
  });

  final ColorScheme colorScheme;
  final Color plumDeep;
  final Color champagne;
  final Color surfaceCard;
  final Color surfaceMuted;
  final Color surfaceAccent;
  final Color bronze;
  final Color bronzeText;
  final Color rose;
  final Color roseStrong;
  final Color roseSoft;
  final Color divider;
  final Color placeholder;
  final Color success;
  final Color successContainer;
  final Color warning;
  final Color warningContainer;
  final Color danger;
  final Color dangerContainer;
  final Color disabledBg;
  final Color disabledFg;

  /// Opacity of the grain overlay on hero and plum surfaces.
  final double grainOpacity;

  final Color focusRingColor;
  final double focusRingWidth;
  final double focusRingOffset;

  final LinearGradient foil;
  final LinearGradient hairline;
  final LinearGradient primaryButtonGradient;
  final LinearGradient secondaryButtonGradient;
  final LinearGradient navPillGradient;
  final RadialGradient bloomChampagne;
  final RadialGradient bloomRose;

  Color get primary => colorScheme.primary;
  Color get onPrimary => colorScheme.onPrimary;
  Color get primaryContainer => colorScheme.primaryContainer;
  Color get onPrimaryContainer => colorScheme.onPrimaryContainer;
  Color get secondary => colorScheme.secondary;
  Color get onSecondary => colorScheme.onSecondary;
  Color get secondaryContainer => colorScheme.secondaryContainer;
  Color get onSecondaryContainer => colorScheme.onSecondaryContainer;
  Color get tertiary => colorScheme.tertiary;
  Color get onTertiary => colorScheme.onTertiary;
  Color get tertiaryContainer => colorScheme.tertiaryContainer;
  Color get onTertiaryContainer => colorScheme.onTertiaryContainer;
  Color get surface => colorScheme.surface;
  Color get onSurface => colorScheme.onSurface;
  Color get onSurfaceVariant => colorScheme.onSurfaceVariant;
  Color get outline => colorScheme.outline;
  Color get error => colorScheme.error;
  Color get scrim => colorScheme.scrim;

  double get minTouchTarget => BeautySpacing.minTouchTarget;

  static BeautyTokens of(BuildContext context) {
    final tokens = Theme.of(context).extension<BeautyTokens>();
    if (tokens == null) {
      throw StateError('BeautyTokens is missing. Use AppTheme.light().');
    }
    return tokens;
  }

  @override
  BeautyTokens copyWith({
    ColorScheme? colorScheme,
    Color? plumDeep,
    Color? champagne,
    Color? surfaceCard,
    Color? surfaceMuted,
    Color? surfaceAccent,
    Color? bronze,
    Color? bronzeText,
    Color? rose,
    Color? roseStrong,
    Color? roseSoft,
    Color? divider,
    Color? placeholder,
    Color? success,
    Color? successContainer,
    Color? warning,
    Color? warningContainer,
    Color? danger,
    Color? dangerContainer,
    Color? disabledBg,
    Color? disabledFg,
    double? grainOpacity,
    Color? focusRingColor,
    double? focusRingWidth,
    double? focusRingOffset,
    LinearGradient? foil,
    LinearGradient? hairline,
    LinearGradient? primaryButtonGradient,
    LinearGradient? secondaryButtonGradient,
    LinearGradient? navPillGradient,
    RadialGradient? bloomChampagne,
    RadialGradient? bloomRose,
  }) {
    return BeautyTokens(
      colorScheme: colorScheme ?? this.colorScheme,
      plumDeep: plumDeep ?? this.plumDeep,
      champagne: champagne ?? this.champagne,
      surfaceCard: surfaceCard ?? this.surfaceCard,
      surfaceMuted: surfaceMuted ?? this.surfaceMuted,
      surfaceAccent: surfaceAccent ?? this.surfaceAccent,
      bronze: bronze ?? this.bronze,
      bronzeText: bronzeText ?? this.bronzeText,
      rose: rose ?? this.rose,
      roseStrong: roseStrong ?? this.roseStrong,
      roseSoft: roseSoft ?? this.roseSoft,
      divider: divider ?? this.divider,
      placeholder: placeholder ?? this.placeholder,
      success: success ?? this.success,
      successContainer: successContainer ?? this.successContainer,
      warning: warning ?? this.warning,
      warningContainer: warningContainer ?? this.warningContainer,
      danger: danger ?? this.danger,
      dangerContainer: dangerContainer ?? this.dangerContainer,
      disabledBg: disabledBg ?? this.disabledBg,
      disabledFg: disabledFg ?? this.disabledFg,
      grainOpacity: grainOpacity ?? this.grainOpacity,
      focusRingColor: focusRingColor ?? this.focusRingColor,
      focusRingWidth: focusRingWidth ?? this.focusRingWidth,
      focusRingOffset: focusRingOffset ?? this.focusRingOffset,
      foil: foil ?? this.foil,
      hairline: hairline ?? this.hairline,
      primaryButtonGradient:
          primaryButtonGradient ?? this.primaryButtonGradient,
      secondaryButtonGradient:
          secondaryButtonGradient ?? this.secondaryButtonGradient,
      navPillGradient: navPillGradient ?? this.navPillGradient,
      bloomChampagne: bloomChampagne ?? this.bloomChampagne,
      bloomRose: bloomRose ?? this.bloomRose,
    );
  }

  @override
  BeautyTokens lerp(covariant BeautyTokens? other, double t) {
    if (other == null) {
      return this;
    }
    return BeautyTokens(
      colorScheme: ColorScheme.lerp(colorScheme, other.colorScheme, t),
      plumDeep: _lerp(plumDeep, other.plumDeep, t),
      champagne: _lerp(champagne, other.champagne, t),
      surfaceCard: _lerp(surfaceCard, other.surfaceCard, t),
      surfaceMuted: _lerp(surfaceMuted, other.surfaceMuted, t),
      surfaceAccent: _lerp(surfaceAccent, other.surfaceAccent, t),
      bronze: _lerp(bronze, other.bronze, t),
      bronzeText: _lerp(bronzeText, other.bronzeText, t),
      rose: _lerp(rose, other.rose, t),
      roseStrong: _lerp(roseStrong, other.roseStrong, t),
      roseSoft: _lerp(roseSoft, other.roseSoft, t),
      divider: _lerp(divider, other.divider, t),
      placeholder: _lerp(placeholder, other.placeholder, t),
      success: _lerp(success, other.success, t),
      successContainer: _lerp(successContainer, other.successContainer, t),
      warning: _lerp(warning, other.warning, t),
      warningContainer: _lerp(warningContainer, other.warningContainer, t),
      danger: _lerp(danger, other.danger, t),
      dangerContainer: _lerp(dangerContainer, other.dangerContainer, t),
      disabledBg: _lerp(disabledBg, other.disabledBg, t),
      disabledFg: _lerp(disabledFg, other.disabledFg, t),
      grainOpacity: lerpDouble(grainOpacity, other.grainOpacity, t)!,
      focusRingColor: _lerp(focusRingColor, other.focusRingColor, t),
      focusRingWidth: lerpDouble(focusRingWidth, other.focusRingWidth, t)!,
      focusRingOffset: lerpDouble(focusRingOffset, other.focusRingOffset, t)!,
      foil: LinearGradient.lerp(foil, other.foil, t)!,
      hairline: LinearGradient.lerp(hairline, other.hairline, t)!,
      primaryButtonGradient: LinearGradient.lerp(
        primaryButtonGradient,
        other.primaryButtonGradient,
        t,
      )!,
      secondaryButtonGradient: LinearGradient.lerp(
        secondaryButtonGradient,
        other.secondaryButtonGradient,
        t,
      )!,
      navPillGradient: LinearGradient.lerp(
        navPillGradient,
        other.navPillGradient,
        t,
      )!,
      bloomChampagne: RadialGradient.lerp(
        bloomChampagne,
        other.bloomChampagne,
        t,
      )!,
      bloomRose: RadialGradient.lerp(bloomRose, other.bloomRose, t)!,
    );
  }
}

Color _lerp(Color a, Color b, double t) => Color.lerp(a, b, t)!;
