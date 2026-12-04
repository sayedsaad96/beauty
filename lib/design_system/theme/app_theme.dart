import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/colors.dart';
import 'package:beauty/design_system/tokens/motion.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/design_system/tokens/typography.dart';
import 'package:material_ui/material_ui.dart';

/// The app theme, built from design tokens only.
///
/// Material surface tint is switched off so elevated surfaces keep their exact
/// token colors; design-system components apply `BeautyElevation` shadows.
abstract final class AppTheme {
  static const colorScheme = ColorScheme.light(
    primary: BeautyColors.primary,
    onPrimary: BeautyColors.onPrimary,
    primaryContainer: BeautyColors.primaryContainer,
    onPrimaryContainer: BeautyColors.champagne,
    secondary: BeautyColors.secondary,
    onSecondary: BeautyColors.onSecondary,
    secondaryContainer: BeautyColors.surfaceAccent,
    onSecondaryContainer: BeautyColors.bronzeText,
    tertiary: BeautyColors.roseStrong,
    onTertiary: BeautyColors.onSecondary,
    tertiaryContainer: BeautyColors.roseSoft,
    onTertiaryContainer: BeautyColors.roseStrong,
    error: BeautyColors.danger,
    onError: BeautyColors.onSecondary,
    errorContainer: BeautyColors.dangerContainer,
    onErrorContainer: BeautyColors.danger,
    surface: BeautyColors.surface,
    onSurface: BeautyColors.onSurface,
    onSurfaceVariant: BeautyColors.onSurfaceVariant,
    surfaceDim: BeautyColors.surfaceMuted,
    surfaceBright: BeautyColors.surfaceCard,
    surfaceContainerLowest: BeautyColors.surfaceCard,
    surfaceContainerLow: BeautyColors.surfaceCard,
    surfaceContainer: BeautyColors.surfaceMuted,
    surfaceContainerHigh: BeautyColors.surfaceMuted,
    surfaceContainerHighest: BeautyColors.surfaceMuted,
    outline: BeautyColors.outline,
    outlineVariant: BeautyColors.divider,
    shadow: BeautyColors.primary,
    scrim: BeautyColors.scrim,
    inverseSurface: BeautyColors.plumDeep,
    onInverseSurface: BeautyColors.onPrimary,
    inversePrimary: BeautyColors.champagne,
    surfaceTint: Colors.transparent,
  );

  static ThemeData light() {
    final ink = BeautyColors.primary.withValues(alpha: 0.12);
    return ThemeData(
      brightness: Brightness.light,
      colorScheme: colorScheme,
      fontFamily: BeautyTypography.sans,
      textTheme: BeautyTypography.textTheme,
      primaryTextTheme: BeautyTypography.primaryTextTheme,
      scaffoldBackgroundColor: BeautyColors.surface,
      cardColor: BeautyColors.surfaceCard,
      dividerColor: BeautyColors.divider,
      hintColor: BeautyColors.placeholder,
      disabledColor: BeautyColors.disabledFg,
      splashColor: ink,
      highlightColor: ink,
      focusColor: ink,
      hoverColor: BeautyColors.primary.withValues(alpha: 0.08),
      materialTapTargetSize: MaterialTapTargetSize.padded,
      visualDensity: VisualDensity.standard,
      splashFactory: InkRipple.splashFactory,
      extensions: const [
        BeautyTokens(colorScheme: colorScheme),
        BeautyRadii(),
        BeautyMotion(),
        BeautySpacing(),
      ],
      filledButtonTheme: FilledButtonThemeData(
        style: _button(
          foreground: BeautyColors.onPrimary,
          background: BeautyColors.primary,
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: _button(
          foreground: BeautyColors.onPrimary,
          background: BeautyColors.primary,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: _button(
          foreground: BeautyColors.primary,
          side: const BorderSide(color: BeautyColors.outline),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: _button(foreground: BeautyColors.primary),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: BeautyColors.surfaceCard,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: BeautySpacing.space16,
          vertical: BeautySpacing.space14,
        ),
        constraints: const BoxConstraints(
          minHeight: BeautySpacing.minTouchTarget,
        ),
        border: _inputBorder(BeautyColors.outline),
        enabledBorder: _inputBorder(BeautyColors.outline),
        focusedBorder: _inputBorder(BeautyColors.bronzeText, width: 2),
        errorBorder: _inputBorder(BeautyColors.danger),
        focusedErrorBorder: _inputBorder(BeautyColors.danger, width: 2),
        labelStyle: BeautyTypography.bodyMedium.copyWith(
          color: BeautyColors.onSurfaceVariant,
        ),
        floatingLabelStyle: BeautyTypography.labelMedium.copyWith(
          color: BeautyColors.bronzeText,
        ),
        hintStyle: BeautyTypography.bodyMedium.copyWith(
          color: BeautyColors.placeholder,
        ),
        helperStyle: BeautyTypography.bodySmall.copyWith(
          color: BeautyColors.onSurfaceVariant,
        ),
        errorStyle: BeautyTypography.bodySmall.copyWith(
          color: BeautyColors.danger,
        ),
        iconColor: BeautyColors.onSurfaceVariant,
        prefixIconColor: BeautyColors.onSurfaceVariant,
        suffixIconColor: BeautyColors.onSurfaceVariant,
      ),
      cardTheme: CardThemeData(
        color: BeautyColors.surfaceCard,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: BeautyRadii.lg,
          side: const BorderSide(color: BeautyColors.divider),
        ),
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: BeautyColors.surfaceCard,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(borderRadius: BeautyRadii.xl),
        titleTextStyle: BeautyTypography.headlineSmall,
        contentTextStyle: BeautyTypography.bodyMedium,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: BeautyColors.surfaceCard,
        modalBackgroundColor: BeautyColors.surfaceCard,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(borderRadius: BeautyRadii.sheet),
        dragHandleColor: BeautyColors.divider,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: BeautyColors.primary,
        contentTextStyle: BeautyTypography.labelLarge.copyWith(
          color: BeautyColors.onPrimary,
        ),
        actionTextColor: BeautyColors.champagne,
        disabledActionTextColor: BeautyColors.champagne.withValues(alpha: 0.38),
        behavior: SnackBarBehavior.floating,
        shape: const RoundedRectangleBorder(borderRadius: BeautyRadii.lg),
      ),
      appBarTheme: AppBarThemeData(
        backgroundColor: BeautyColors.surface,
        foregroundColor: BeautyColors.onSurface,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: BeautyTypography.titleMedium,
      ),
      dividerTheme: const DividerThemeData(
        color: BeautyColors.divider,
        thickness: 1,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: BeautyColors.surfaceMuted,
        labelStyle: BeautyTypography.labelMedium,
        side: BorderSide.none,
        shape: const RoundedRectangleBorder(borderRadius: BeautyRadii.md),
      ),
    );
  }

  static ButtonStyle _button({
    required Color foreground,
    Color? background,
    BorderSide? side,
  }) {
    return ButtonStyle(
      foregroundColor: WidgetStateProperty.resolveWith<Color?>((states) {
        if (states.contains(WidgetState.disabled)) {
          return BeautyColors.disabledFg;
        }
        return foreground;
      }),
      backgroundColor: WidgetStateProperty.resolveWith<Color?>((states) {
        if (states.contains(WidgetState.disabled)) {
          return BeautyColors.disabledBg;
        }
        return background ?? Colors.transparent;
      }),
      overlayColor: WidgetStateProperty.resolveWith<Color?>((states) {
        return foreground.withValues(
          alpha: states.contains(WidgetState.pressed) ? 0.12 : 0.08,
        );
      }),
      side: side == null ? null : WidgetStatePropertyAll(side),
      minimumSize: const WidgetStatePropertyAll(
        Size(64, BeautySpacing.minTouchTarget),
      ),
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(
          horizontal: BeautySpacing.space16,
          vertical: BeautySpacing.space12,
        ),
      ),
      shape: const WidgetStatePropertyAll(
        RoundedRectangleBorder(borderRadius: BeautyRadii.lg),
      ),
      textStyle: const WidgetStatePropertyAll(BeautyTypography.labelLarge),
      animationDuration: BeautyMotion.motionFast,
      tapTargetSize: MaterialTapTargetSize.padded,
      visualDensity: VisualDensity.standard,
    );
  }

  static OutlineInputBorder _inputBorder(Color color, {double width = 1}) {
    return OutlineInputBorder(
      borderRadius: BeautyRadii.md,
      borderSide: BorderSide(color: color, width: width),
    );
  }
}
