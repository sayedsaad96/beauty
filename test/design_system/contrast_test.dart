import 'dart:math' as math;

import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/colors.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

typedef _Pair = (String foreground, Color on, String background, Color color);

const _bodyText = 4.5;
const _largeText = 3.0;
const _boundary = 3.0;

final _theme = AppTheme.light();
final _tokens = _theme.extension<BeautyTokens>()!;

/// Pairs that design-system.md §1 lists as text, read through the theme.
final _textPairs = <_Pair>[
  ('onPrimary', _tokens.onPrimary, 'primary', _tokens.primary),
  (
    'onPrimary',
    _tokens.onPrimary,
    'primaryContainer',
    _tokens.primaryContainer,
  ),
  ('onPrimary', _tokens.onPrimary, 'plumDeep', _tokens.plumDeep),
  ('champagne', _tokens.champagne, 'primary', _tokens.primary),
  (
    'champagne',
    _tokens.champagne,
    'primaryContainer',
    _tokens.primaryContainer,
  ),
  ('champagne', _tokens.champagne, 'plumDeep', _tokens.plumDeep),
  ('onSurface', _tokens.onSurface, 'surface', _tokens.surface),
  ('onSurface', _tokens.onSurface, 'surfaceCard', _tokens.surfaceCard),
  ('onSurface', _tokens.onSurface, 'surfaceMuted', _tokens.surfaceMuted),
  ('onSurface', _tokens.onSurface, 'surfaceAccent', _tokens.surfaceAccent),
  ('onSurfaceVariant', _tokens.onSurfaceVariant, 'surface', _tokens.surface),
  (
    'onSurfaceVariant',
    _tokens.onSurfaceVariant,
    'surfaceCard',
    _tokens.surfaceCard,
  ),
  (
    'onSurfaceVariant',
    _tokens.onSurfaceVariant,
    'surfaceMuted',
    _tokens.surfaceMuted,
  ),
  (
    'onSurfaceVariant',
    _tokens.onSurfaceVariant,
    'surfaceAccent',
    _tokens.surfaceAccent,
  ),
  ('bronzeText', _tokens.bronzeText, 'surface', _tokens.surface),
  ('bronzeText', _tokens.bronzeText, 'surfaceCard', _tokens.surfaceCard),
  ('bronzeText', _tokens.bronzeText, 'surfaceAccent', _tokens.surfaceAccent),
  ('onSecondary', _tokens.onSecondary, 'secondary', _tokens.secondary),
  (
    'onSecondary',
    _tokens.onSecondary,
    'secondaryGradientStart',
    BeautyColors.secondaryGradientStart,
  ),
  (
    'onSecondary',
    _tokens.onSecondary,
    'secondaryGradientEnd',
    BeautyColors.secondaryGradientEnd,
  ),
  ('roseStrong', _tokens.roseStrong, 'roseSoft', _tokens.roseSoft),
  ('onSecondary', _tokens.onSecondary, 'roseStrong', _tokens.roseStrong),
  ('success', _tokens.success, 'successContainer', _tokens.successContainer),
  ('onSecondary', _tokens.onSecondary, 'success', _tokens.success),
  ('warning', _tokens.warning, 'warningContainer', _tokens.warningContainer),
  ('onSecondary', _tokens.onSecondary, 'warning', _tokens.warning),
  ('danger', _tokens.danger, 'dangerContainer', _tokens.dangerContainer),
  ('onSecondary', _tokens.onSecondary, 'danger', _tokens.danger),
  ('danger', _tokens.danger, 'surfaceCard', _tokens.surfaceCard),
  ('danger', _tokens.danger, 'surface', _tokens.surface),
  ('placeholder', _tokens.placeholder, 'surfaceCard', _tokens.surfaceCard),
  ('placeholder', _tokens.placeholder, 'surface', _tokens.surface),
];

/// `bronze` is decorative: icons of 24dp and text of 24sp and larger.
final _largeTextPairs = <_Pair>[
  ('bronze', _tokens.bronze, 'surface', _tokens.surface),
  ('bronze', _tokens.bronze, 'surfaceCard', _tokens.surfaceCard),
  ('bronze', _tokens.bronze, 'surfaceAccent', _tokens.surfaceAccent),
  ('bronze', _tokens.bronze, 'primary', _tokens.primary),
];

/// Input borders and outline buttons sit on these surfaces. `surfaceMuted`
/// (segmented tracks, neutral chips) is not one of them: it measures 2.95:1
/// against `outline`, so borders must not be placed there.
final _outlinePairs = <_Pair>[
  ('outline', _tokens.outline, 'surface', _tokens.surface),
  ('outline', _tokens.outline, 'surfaceCard', _tokens.surfaceCard),
  ('outline', _tokens.outline, 'surfaceAccent', _tokens.surfaceAccent),
];

/// WCAG 2.x relative luminance. [Color] channels are already 0 to 1.
double _luminance(Color color) {
  double linear(double channel) {
    return channel <= 0.04045
        ? channel / 12.92
        : math.pow((channel + 0.055) / 1.055, 2.4).toDouble();
  }

  return 0.2126 * linear(color.r) +
      0.7152 * linear(color.g) +
      0.0722 * linear(color.b);
}

double _contrast(Color first, Color second) {
  final a = _luminance(first);
  final b = _luminance(second);
  return (math.max(a, b) + 0.05) / (math.min(a, b) + 0.05);
}

void _requireAtLeast(String name, List<_Pair> pairs, double minimum) {
  group(name, () {
    for (final (foreground, on, background, color) in pairs) {
      test('$foreground on $background is at least $minimum', () {
        expect(_contrast(on, color), greaterThanOrEqualTo(minimum));
      });
    }
  });
}

void main() {
  group('design token contrast', () {
    test('matches the ratios published in design-system-extraction.md', () {
      expect(
        _contrast(_tokens.onSurface, _tokens.surface),
        closeTo(14.35, 0.01),
      );
      expect(
        _contrast(_tokens.onSurfaceVariant, _tokens.surface),
        closeTo(5.27, 0.01),
      );
      expect(
        _contrast(_tokens.success, _tokens.successContainer),
        closeTo(5.93, 0.01),
      );
      expect(
        _contrast(_tokens.warning, _tokens.warningContainer),
        closeTo(4.75, 0.01),
      );
      expect(
        _contrast(_tokens.danger, _tokens.dangerContainer),
        closeTo(6.14, 0.01),
      );
      expect(
        _contrast(_tokens.roseStrong, _tokens.roseSoft),
        closeTo(4.91, 0.01),
      );
      expect(_contrast(_tokens.outline, _tokens.surface), closeTo(3.33, 0.01));
      expect(
        _contrast(_tokens.outline, _tokens.surfaceCard),
        closeTo(3.67, 0.01),
      );
    });

    _requireAtLeast('body text', _textPairs, _bodyText);
    _requireAtLeast('large text and icons', _largeTextPairs, _largeText);
    _requireAtLeast(
      'input borders and outline buttons',
      _outlinePairs,
      _boundary,
    );

    test('disabled controls stay legible', () {
      expect(
        _contrast(_tokens.disabledFg, _tokens.disabledBg),
        greaterThanOrEqualTo(_largeText),
      );
    });

    group('pairs the spec forbids stay below the threshold', () {
      test('onSurfaceVariant is never placed on divider', () {
        expect(
          _contrast(_tokens.onSurfaceVariant, _tokens.divider),
          lessThan(_bodyText),
        );
      });

      test('bronze stays decorative, which is why bronzeText exists', () {
        expect(_contrast(_tokens.bronze, _tokens.surface), lessThan(_bodyText));
      });

      test('divider stays decorative, which is why outline exists', () {
        expect(
          _contrast(_tokens.divider, _tokens.surface),
          lessThan(_boundary),
        );
      });
    });
  });
}
