import 'dart:io';

import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/colors.dart';
import 'package:beauty/design_system/tokens/elevation.dart';
import 'package:beauty/design_system/tokens/motion.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/design_system/tokens/typography.dart';
import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _sheetKey = ValueKey('token_sheet');
const _specimen = 'مكياج عروسة ٢٠٢٦';

const _swatches = <(String, Color)>[
  ('primary', BeautyColors.primary),
  ('primaryContainer', BeautyColors.primaryContainer),
  ('plumDeep', BeautyColors.plumDeep),
  ('onPrimary', BeautyColors.onPrimary),
  ('champagne', BeautyColors.champagne),
  ('surface', BeautyColors.surface),
  ('surfaceCard', BeautyColors.surfaceCard),
  ('surfaceMuted', BeautyColors.surfaceMuted),
  ('surfaceAccent', BeautyColors.surfaceAccent),
  ('onSurface', BeautyColors.onSurface),
  ('onSurfaceVariant', BeautyColors.onSurfaceVariant),
  ('bronze', BeautyColors.bronze),
  ('bronzeText', BeautyColors.bronzeText),
  ('rose', BeautyColors.rose),
  ('roseStrong', BeautyColors.roseStrong),
  ('roseSoft', BeautyColors.roseSoft),
  ('divider', BeautyColors.divider),
  ('outline', BeautyColors.outline),
  ('placeholder', BeautyColors.placeholder),
  ('success', BeautyColors.success),
  ('successContainer', BeautyColors.successContainer),
  ('warning', BeautyColors.warning),
  ('warningContainer', BeautyColors.warningContainer),
  ('danger', BeautyColors.danger),
  ('dangerContainer', BeautyColors.dangerContainer),
  ('disabledBg', BeautyColors.disabledBg),
  ('disabledFg', BeautyColors.disabledFg),
];

/// Size, weight, line height and family of every §2 style.
const _scale = <String, (double, FontWeight, double, String)>{
  'displayLarge': (34, FontWeight.w700, 1.25, BeautyTypography.display),
  'displayMedium': (34, FontWeight.w700, 1.25, BeautyTypography.display),
  'displaySmall': (34, FontWeight.w700, 1.25, BeautyTypography.display),
  'headlineLarge': (28, FontWeight.w700, 1.3, BeautyTypography.display),
  'headlineMedium': (24, FontWeight.w700, 1.3, BeautyTypography.display),
  'headlineSmall': (21, FontWeight.w700, 1.35, BeautyTypography.display),
  'titleLarge': (18, FontWeight.w600, 1.4, BeautyTypography.sans),
  'titleMedium': (16, FontWeight.w600, 1.45, BeautyTypography.sans),
  'titleSmall': (14, FontWeight.w600, 1.45, BeautyTypography.sans),
  'bodyLarge': (16, FontWeight.w400, 1.6, BeautyTypography.sans),
  'bodyMedium': (14, FontWeight.w400, 1.6, BeautyTypography.sans),
  'bodySmall': (13, FontWeight.w400, 1.55, BeautyTypography.sans),
  'labelLarge': (14, FontWeight.w500, 1.3, BeautyTypography.sans),
  'labelMedium': (13, FontWeight.w500, 1.3, BeautyTypography.sans),
  'labelSmall': (12, FontWeight.w500, 1.3, BeautyTypography.sans),
};

Map<String, TextStyle?> _slots(TextTheme text) => {
  'displayLarge': text.displayLarge,
  'displayMedium': text.displayMedium,
  'displaySmall': text.displaySmall,
  'headlineLarge': text.headlineLarge,
  'headlineMedium': text.headlineMedium,
  'headlineSmall': text.headlineSmall,
  'titleLarge': text.titleLarge,
  'titleMedium': text.titleMedium,
  'titleSmall': text.titleSmall,
  'bodyLarge': text.bodyLarge,
  'bodyMedium': text.bodyMedium,
  'bodySmall': text.bodySmall,
  'labelLarge': text.labelLarge,
  'labelMedium': text.labelMedium,
  'labelSmall': text.labelSmall,
};

/// Loads every font that `pubspec.yaml` declares, through the asset bundle.
Future<void> _loadDeclaredFonts() async {
  final familyPattern = RegExp(r'^\s*- family: (\S+)\s*$');
  final assetPattern = RegExp(r'^\s*- asset: (\S+)\s*$');
  final loaders = <String, FontLoader>{};
  for (final line in File('pubspec.yaml').readAsLinesSync()) {
    final family = familyPattern.firstMatch(line);
    if (family != null) {
      loaders[family.group(1)!] = FontLoader(family.group(1)!);
      continue;
    }
    final asset = assetPattern.firstMatch(line);
    if (asset != null) {
      final current = loaders.entries.last.value;
      current.addFont(rootBundle.load(asset.group(1)!));
    }
  }
  expect(
    loaders.keys,
    unorderedEquals(['IBMPlexSansArabic', 'Amiri', 'CormorantGaramond']),
  );
  for (final loader in loaders.values) {
    await loader.load();
  }
}

/// The app theme around the token sheet, laid out right to left.
class _SheetApp extends StatelessWidget {
  const _SheetApp({this.textScale = 1});

  final double textScale;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      theme: AppTheme.light(),
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(textScale)),
          child: Directionality(
            textDirection: TextDirection.rtl,
            child: SingleChildScrollView(
              child: RepaintBoundary(
                key: _sheetKey,
                child: const _TokenSheet(),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  const _SectionTitle(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(
        top: BeautySpacing.space24,
        bottom: BeautySpacing.space12,
      ),
      child: Text(label, style: Theme.of(context).textTheme.titleMedium),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch(this.name, this.color);

  final String name;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final dark = color.computeLuminance() < 0.5;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 76,
          height: BeautySpacing.minTouchTarget,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BeautyRadii.md,
            border: Border.all(color: BeautyColors.divider),
          ),
          child: Text(
            'أأ',
            style: text.headlineSmall!.copyWith(
              color: dark ? BeautyColors.onPrimary : BeautyColors.onSurface,
            ),
          ),
        ),
        const SizedBox(height: BeautySpacing.space4),
        Text(name, style: text.labelSmall),
      ],
    );
  }
}

class _RadiusSample extends StatelessWidget {
  const _RadiusSample(this.name, this.radius);

  final String name;
  final BorderRadius radius;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 76,
          height: BeautySpacing.minTouchTarget,
          decoration: BoxDecoration(
            color: BeautyColors.surfaceMuted,
            border: Border.all(color: BeautyColors.outline),
            borderRadius: radius,
          ),
        ),
        const SizedBox(height: BeautySpacing.space4),
        Text(name, style: Theme.of(context).textTheme.labelSmall),
      ],
    );
  }
}

/// Colors, gradients, the type scale, spacing and radii in one column.
class _TokenSheet extends StatelessWidget {
  const _TokenSheet();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final tokens = BeautyTokens.of(context);
    return Material(
      color: BeautyColors.surface,
      child: SizedBox(
        width: double.infinity,
        child: Padding(
          padding: const EdgeInsets.all(BeautySpacing.gutter),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('رموز التصميم', style: text.headlineLarge),
              const SizedBox(height: BeautySpacing.space4),
              Text(
                'Design tokens · IBM Plex Sans Arabic',
                textDirection: TextDirection.ltr,
                textAlign: TextAlign.start,
                style: text.labelSmall!.copyWith(
                  color: BeautyColors.bronzeText,
                ),
              ),
              const _SectionTitle('الألوان'),
              Wrap(
                spacing: BeautySpacing.space12,
                runSpacing: BeautySpacing.space16,
                children: [
                  for (final (name, color) in _swatches) _Swatch(name, color),
                ],
              ),
              const _SectionTitle('التدرجات'),
              Container(
                height: BeautySpacing.space16,
                decoration: BoxDecoration(
                  gradient: tokens.foil,
                  borderRadius: BeautyRadii.pill,
                ),
              ),
              const SizedBox(height: BeautySpacing.space8),
              Container(
                height: 1,
                decoration: BoxDecoration(gradient: tokens.hairline),
              ),
              const SizedBox(height: BeautySpacing.space16),
              Container(
                height: BeautySpacing.minTouchTarget,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: tokens.primaryButtonGradient,
                  borderRadius: BeautyRadii.lg,
                ),
                child: Text(
                  'زر رئيسي',
                  style: text.labelLarge!.copyWith(
                    color: BeautyColors.onPrimary,
                  ),
                ),
              ),
              const SizedBox(height: BeautySpacing.space8),
              Container(
                height: BeautySpacing.minTouchTarget,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  gradient: tokens.secondaryButtonGradient,
                  borderRadius: BeautyRadii.lg,
                ),
                child: Text(
                  'زر ثانوي',
                  style: text.labelLarge!.copyWith(
                    color: BeautyColors.onSecondary,
                  ),
                ),
              ),
              const SizedBox(height: BeautySpacing.space16),
              Container(
                height: 96,
                decoration: BoxDecoration(
                  color: BeautyColors.plumDeep,
                  gradient: tokens.bloomRose,
                  borderRadius: BeautyRadii.lg,
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: tokens.bloomChampagne,
                    borderRadius: BeautyRadii.lg,
                  ),
                  child: Center(
                    child: Text(
                      'BEAUTY STUDIO',
                      textDirection: TextDirection.ltr,
                      style: BeautyTypography.wordmark(
                        BeautyTypography.wordmarkMd,
                        color: BeautyColors.champagne,
                      ),
                    ),
                  ),
                ),
              ),
              const _SectionTitle('مقياس الخطوط'),
              for (final entry in _slots(text).entries)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: BeautySpacing.space4,
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 104,
                        child: Text(entry.key, style: text.labelSmall),
                      ),
                      Expanded(
                        child: Text(
                          _specimen,
                          textDirection: TextDirection.rtl,
                          style: entry.value,
                        ),
                      ),
                    ],
                  ),
                ),
              const _SectionTitle('المسافات'),
              for (final value in const [
                BeautySpacing.space2,
                BeautySpacing.space4,
                BeautySpacing.space6,
                BeautySpacing.space8,
                BeautySpacing.space10,
                BeautySpacing.space12,
                BeautySpacing.space14,
                BeautySpacing.space16,
                BeautySpacing.space20,
                BeautySpacing.space24,
                BeautySpacing.space32,
              ])
                Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: BeautySpacing.space2,
                  ),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 24,
                        child: Text('$value', style: text.labelSmall),
                      ),
                      Container(
                        width: value,
                        height: BeautySpacing.space8,
                        color: BeautyColors.primary,
                      ),
                    ],
                  ),
                ),
              const _SectionTitle('الزوايا'),
              Wrap(
                spacing: BeautySpacing.space12,
                runSpacing: BeautySpacing.space16,
                children: [
                  _RadiusSample('sm', BeautyRadii.sm),
                  _RadiusSample('md', BeautyRadii.md),
                  _RadiusSample('lg', BeautyRadii.lg),
                  _RadiusSample('xl', BeautyRadii.xl),
                  _RadiusSample('sheet', BeautyRadii.sheet),
                  _RadiusSample('pill', BeautyRadii.pill),
                  _RadiusSample('arch', BeautyRadii.arch(76)),
                ],
              ),
              const _SectionTitle('المكوّنات'),
              Wrap(
                spacing: BeautySpacing.space12,
                runSpacing: BeautySpacing.space12,
                children: [
                  FilledButton(onPressed: () {}, child: const Text('زر رئيسي')),
                  OutlinedButton(
                    onPressed: () {},
                    child: const Text('زر محدد'),
                  ),
                  TextButton(onPressed: () {}, child: const Text('زر نصي')),
                ],
              ),
              const SizedBox(height: BeautySpacing.space16),
              const TextField(
                decoration: InputDecoration(
                  labelText: 'الاسم',
                  hintText: 'اسمك',
                ),
              ),
              const SizedBox(height: BeautySpacing.space16),
              const TextField(
                decoration: InputDecoration(
                  labelText: 'الهاتف',
                  errorText: 'رقم الهاتف غير صحيح',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Width of [sample] in [family]; equal widths mean a font did not load.
double _widthOf(
  String family,
  String sample, {
  FontWeight weight = FontWeight.w400,
}) {
  final painter = TextPainter(
    text: TextSpan(
      text: sample,
      style: TextStyle(fontFamily: family, fontSize: 20, fontWeight: weight),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width;
}

void main() {
  setUpAll(_loadDeclaredFonts);

  group('AppTheme.light()', () {
    final theme = AppTheme.light();
    final tokens = theme.extension<BeautyTokens>()!;

    test('maps the §2 scale onto every text theme slot', () {
      final slots = _slots(theme.textTheme);
      expect(slots.keys, unorderedEquals(_scale.keys));
      for (final entry in _scale.entries) {
        final name = entry.key;
        final (size, weight, height, family) = entry.value;
        final style = slots[name]!;
        expect(style.fontSize, size, reason: name);
        expect(style.fontWeight, weight, reason: name);
        expect(style.height, height, reason: name);
        expect(style.fontFamily, family, reason: name);
        expect(style.letterSpacing, 0, reason: '$name adds no letter spacing');
        expect(style.color, BeautyColors.onSurface, reason: name);
      }
    });

    test('maps the §1 colors onto the scheme and the tokens', () {
      final scheme = theme.colorScheme;
      expect(scheme.primary, BeautyColors.primary);
      expect(scheme.primaryContainer, BeautyColors.primaryContainer);
      expect(scheme.onPrimaryContainer, BeautyColors.champagne);
      expect(scheme.secondary, BeautyColors.secondary);
      expect(scheme.secondaryContainer, BeautyColors.surfaceAccent);
      expect(scheme.tertiary, BeautyColors.roseStrong);
      expect(scheme.tertiaryContainer, BeautyColors.roseSoft);
      expect(scheme.error, BeautyColors.danger);
      expect(scheme.errorContainer, BeautyColors.dangerContainer);
      expect(scheme.surface, BeautyColors.surface);
      expect(scheme.surfaceContainerLowest, BeautyColors.surfaceCard);
      expect(scheme.surfaceContainer, BeautyColors.surfaceMuted);
      expect(scheme.onSurfaceVariant, BeautyColors.onSurfaceVariant);
      expect(scheme.outline, BeautyColors.outline);
      expect(scheme.outlineVariant, BeautyColors.divider);
      expect(scheme.scrim, BeautyColors.scrim);
      expect(scheme.inverseSurface, BeautyColors.plumDeep);
      expect(tokens.surfaceCard, BeautyColors.surfaceCard);
      expect(tokens.bronze, BeautyColors.bronze);
      expect(tokens.bronzeText, BeautyColors.bronzeText);
      expect(tokens.placeholder, BeautyColors.placeholder);
      expect(tokens.disabledBg, BeautyColors.disabledBg);
      expect(tokens.grainOpacity, 0.07);
      expect(theme.scaffoldBackgroundColor, BeautyColors.surface);
      expect(theme.cardColor, BeautyColors.surfaceCard);
      expect(theme.dividerColor, BeautyColors.divider);
    });

    test('keeps elevated surfaces on their token colors', () {
      final tint = theme.colorScheme.surfaceTint;
      expect(tint, Colors.transparent);
      expect(
        ElevationOverlay.applySurfaceTint(
          BeautyColors.surfaceCard,
          tint,
          BeautySpacing.space32,
        ),
        BeautyColors.surfaceCard,
      );
      expect(theme.colorScheme.shadow, BeautyColors.primary);
    });

    test('registers the token extensions', () {
      expect(theme.extension<BeautyTokens>(), same(tokens));
      expect(theme.extension<BeautyRadii>(), isA<BeautyRadii>());
      expect(theme.extension<BeautyMotion>(), isA<BeautyMotion>());
      expect(theme.extension<BeautySpacing>(), isA<BeautySpacing>());
    });

    test('requires 48dp buttons and inputs', () {
      final buttonStyles = [
        theme.filledButtonTheme.style,
        theme.elevatedButtonTheme.style,
        theme.outlinedButtonTheme.style,
        theme.textButtonTheme.style,
      ];
      for (final style in buttonStyles) {
        expect(style!.minimumSize!.resolve(const {})!.height, 48);
        expect(style.tapTargetSize, MaterialTapTargetSize.padded);
        expect(style.shape!.resolve(const {})!.side, BorderSide.none);
      }
      expect(theme.materialTapTargetSize, MaterialTapTargetSize.padded);
      expect(theme.inputDecorationTheme.constraints!.minHeight, 48);
      expect(theme.inputDecorationTheme.filled, isTrue);
      expect(theme.inputDecorationTheme.fillColor, BeautyColors.surfaceCard);
    });

    test('defines plum elevation shadows', () {
      const expected = [
        (BeautyElevation.e1, 2.0, 8.0, 0.08),
        (BeautyElevation.e2, 8.0, 20.0, 0.22),
        (BeautyElevation.e3, 12.0, 30.0, 0.25),
      ];
      for (final (shadows, dy, blur, alpha) in expected) {
        final shadow = shadows.single;
        expect(shadow.offset, Offset(0, dy));
        expect(shadow.blurRadius, blur);
        expect(shadow.spreadRadius, 0);
        expect(shadow.color.a, closeTo(alpha, 0.005));
        expect(shadow.color.withValues(alpha: 1), BeautyColors.primary);
      }
    });

    test('defines radii, spacing and motion constants', () {
      expect(BeautyRadii.sm.topLeft.x, 8);
      expect(BeautyRadii.md.topLeft.x, 12);
      expect(BeautyRadii.lg.topLeft.x, 16);
      expect(BeautyRadii.xl.topLeft.x, 24);
      expect(BeautyRadii.sheet.topLeft, const Radius.circular(30));
      expect(BeautyRadii.pill.topLeft.x, 999);
      expect(
        BeautyRadii.arch(100),
        const BorderRadius.vertical(
          top: Radius.circular(50),
          bottom: Radius.circular(22),
        ),
      );
      expect(BeautyRadii.archSm(100).bottomLeft, const Radius.circular(14));
      expect(
        [
          BeautySpacing.space2,
          BeautySpacing.space4,
          BeautySpacing.space6,
          BeautySpacing.space8,
          BeautySpacing.space10,
          BeautySpacing.space12,
          BeautySpacing.space14,
          BeautySpacing.space16,
          BeautySpacing.space20,
          BeautySpacing.space24,
          BeautySpacing.space32,
        ],
        [2, 4, 6, 8, 10, 12, 14, 16, 20, 24, 32],
      );
      expect(BeautySpacing.gutter, 16);
      expect(BeautySpacing.cardPadding, 16);
      expect(
        [
          BeautyMotion.motionFast,
          BeautyMotion.motionBase,
          BeautyMotion.motionScreen,
          BeautyMotion.motionSheet,
          BeautyMotion.motionEnter,
        ],
        const [
          Duration(milliseconds: 200),
          Duration(milliseconds: 350),
          Duration(milliseconds: 380),
          Duration(milliseconds: 420),
          Duration(milliseconds: 700),
        ],
      );
      expect(
        [
          BeautyMotion.stagger1,
          BeautyMotion.stagger2,
          BeautyMotion.stagger3,
          BeautyMotion.stagger4,
        ],
        const [
          Duration(milliseconds: 80),
          Duration(milliseconds: 160),
          Duration(milliseconds: 260),
          Duration(milliseconds: 380),
        ],
      );
      const standard = Cubic(0.2, 0.7, 0.2, 1);
      const emphasized = Cubic(0.2, 0.8, 0.2, 1);
      for (final t in [0.0, 0.25, 0.5, 0.75, 1.0]) {
        expect(BeautyMotion.easeStandard.transform(t), standard.transform(t));
        expect(
          BeautyMotion.easeEmphasized.transform(t),
          emphasized.transform(t),
        );
      }
      expect(standard.transform(0.5), isNot(emphasized.transform(0.5)));
      expect(
        [
          BeautyMotion.kenBurnsLoop,
          BeautyMotion.foilSweepLoop,
          BeautyMotion.sparkleLoop,
          BeautyMotion.shimmerLoop,
        ],
        const [
          Duration(seconds: 18),
          Duration(seconds: 7),
          Duration(milliseconds: 3200),
          Duration(milliseconds: 1600),
        ],
      );
    });

    test('defines the wordmark style for Latin text only', () {
      final style = BeautyTypography.wordmark(BeautyTypography.wordmarkMd);
      expect(style.fontFamily, 'CormorantGaramond');
      expect(style.fontWeight, FontWeight.w600);
      expect(style.fontSize, 20);
      expect(style.letterSpacing, closeTo(20 * 0.22, 0.001));
      expect(BeautyTypography.minSize, BeautyTypography.labelSmall.fontSize);
    });
  });

  testWidgets('exposes the tokens through of(context)', (tester) async {
    late BeautyTokens tokens;
    late BeautyRadii radii;
    late BeautySpacing spacing;
    late BeautyMotion motion;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Builder(
          builder: (context) {
            tokens = BeautyTokens.of(context);
            radii = BeautyRadii.of(context);
            spacing = BeautySpacing.of(context);
            motion = BeautyMotion.of(context);
            return const SizedBox();
          },
        ),
      ),
    );
    expect(tokens.primary, BeautyColors.primary);
    expect(tokens.success, BeautyColors.success);
    expect(radii, isA<BeautyRadii>());
    expect(spacing.gutterPadding, const EdgeInsets.all(16));
    expect(motion.base, BeautyMotion.motionBase);
    expect(motion.stagger(3), BeautyMotion.stagger3);
    expect(motion.loopsEnabled, isTrue);
  });

  testWidgets(
    'BeautyMotion.of(context) uses zero durations when animations are disabled',
    (tester) async {
      late BeautyMotion motion;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          home: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: true),
              child: Builder(
                builder: (context) {
                  motion = BeautyMotion.of(context);
                  return const SizedBox();
                },
              ),
            ),
          ),
        ),
      );
      expect(motion.reducedMotion, isTrue);
      expect(motion.fast, Duration.zero);
      expect(motion.base, Duration.zero);
      expect(motion.screen, Duration.zero);
      expect(motion.sheet, Duration.zero);
      expect(motion.enter, Duration.zero);
      expect(motion.stagger(1), Duration.zero);
      expect(motion.loopsEnabled, isFalse);
    },
  );

  testWidgets('of(context) fails clearly when the theme is missing', (
    tester,
  ) async {
    late BeautyTokens Function() read;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) {
            read = () => BeautyTokens.of(context);
            return const SizedBox();
          },
        ),
      ),
    );
    expect(read, throwsStateError);
  });

  testWidgets('the bundled fonts render Arabic and Latin text', (tester) async {
    final fallbackArabic = _widthOf('missing-family', 'مكياج');
    final fallbackLatin = _widthOf('missing-family', 'Studio');
    for (final family in [
      BeautyTypography.sans,
      BeautyTypography.display,
      BeautyTypography.wordmarkFamily,
    ]) {
      expect(
        _widthOf(family, 'Studio'),
        isNot(closeTo(fallbackLatin, 0.01)),
        reason: '$family has Latin glyphs',
      );
    }
    for (final family in [BeautyTypography.sans, BeautyTypography.display]) {
      expect(
        _widthOf(family, 'مكياج'),
        isNot(closeTo(fallbackArabic, 0.01)),
        reason: '$family has Arabic glyphs',
      );
      expect(
        _widthOf(family, 'Studio', weight: FontWeight.w700),
        isNot(_widthOf(family, 'Studio')),
        reason: '$family has a bold face',
      );
    }
    expect(
      _widthOf(BeautyTypography.sans, 'Studio', weight: FontWeight.w500),
      isNot(_widthOf(BeautyTypography.sans, 'Studio')),
      reason: 'IBM Plex Sans Arabic has a medium face',
    );
    expect(
      _widthOf(BeautyTypography.sans, 'Studio', weight: FontWeight.w600),
      isNot(_widthOf(BeautyTypography.sans, 'Studio')),
      reason: 'IBM Plex Sans Arabic has a semibold face',
    );
  });

  testWidgets('buttons and inputs measure at least 48dp', (tester) async {
    await tester.pumpWidget(const _SheetApp());
    expect(
      tester.getSize(find.byType(FilledButton)).height,
      greaterThanOrEqualTo(48),
    );
    expect(
      tester.getSize(find.byType(OutlinedButton)).height,
      greaterThanOrEqualTo(48),
    );
    expect(
      tester.getSize(find.byType(TextButton)).height,
      greaterThanOrEqualTo(48),
    );
    for (final element in find.byType(TextField).evaluate()) {
      expect(
        tester.getSize(find.byWidget(element.widget)).height,
        greaterThanOrEqualTo(48),
      );
    }
  });

  testWidgets('token sheet is laid out right to left', (tester) async {
    await tester.pumpWidget(const _SheetApp());
    final context = tester.element(find.byKey(_sheetKey));
    expect(Directionality.of(context), TextDirection.rtl);
    expect(find.text('رموز التصميم'), findsOneWidget);
  });

  testWidgets('token sheet matches its golden', (tester) async {
    tester.view.physicalSize = const Size(720, 12000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const _SheetApp());
    await expectLater(
      find.byKey(_sheetKey),
      matchesGoldenFile('goldens/token_sheet_rtl.png'),
    );
  });

  testWidgets('token sheet has no overflow at 200% text scale', (tester) async {
    tester.view.physicalSize = const Size(720, 12000);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const _SheetApp(textScale: 2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('token sheet meets the tap target guidelines', (tester) async {
    final handle = tester.ensureSemantics();
    try {
      await tester.pumpWidget(const _SheetApp());
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    } finally {
      handle.dispose();
    }
  });
}
