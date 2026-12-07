import 'dart:io';

import 'package:beauty/app/app.dart' show appLocalizationDelegates;
import 'package:beauty/core/time/cairo_time.dart';
import 'package:beauty/design_system/catalog/catalog_screen.dart';
import 'package:beauty/design_system/components/decorations.dart';
import 'package:beauty/design_system/components/overlays.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _capture = ValueKey('component-capture');

Future<void> _loadFonts() async {
  final fonts = {
    'IBMPlexSansArabic': [
      'IBMPlexSansArabic-Regular.ttf',
      'IBMPlexSansArabic-Medium.ttf',
      'IBMPlexSansArabic-SemiBold.ttf',
      'IBMPlexSansArabic-Bold.ttf',
    ],
    'Amiri': ['Amiri-Regular.ttf', 'Amiri-Bold.ttf'],
    'CormorantGaramond': ['CormorantGaramond-SemiBold.ttf'],
  };
  for (final entry in fonts.entries) {
    final loader = FontLoader(entry.key);
    for (final file in entry.value) {
      loader.addFont(rootBundle.load('assets/fonts/$file'));
    }
    await loader.load();
  }
  final icons = FontLoader('MaterialIcons')
    ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  await icons.load();
  final lucide = FontLoader('packages/lucide_icons_flutter/Lucide')
    ..addFont(
      rootBundle.load('packages/lucide_icons_flutter/assets/lucide.ttf'),
    );
  await lucide.load();
}

Future<void> _render(
  WidgetTester tester,
  double textScale,
  Widget sample,
) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(360, 2800);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      locale: const Locale('ar'),
      supportedLocales: AppLocalizations.supportedLocales,
      localizationsDelegates: appLocalizationDelegates,
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(textScale),
          disableAnimations: true,
        ),
        child: child!,
      ),
      home: Scaffold(
        body: SingleChildScrollView(
          child: RepaintBoundary(
            key: _capture,
            child: Material(
              color: AppTheme.colorScheme.surface,
              child: Padding(
                padding: const EdgeInsets.all(BeautySpacing.gutter),
                child: sample,
              ),
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
  expect(
    Directionality.of(tester.element(find.byKey(_capture))),
    TextDirection.rtl,
  );
  expect(tester.takeException(), isNull);
  final semantics = tester.ensureSemantics();
  try {
    await tester.pump();
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  } finally {
    semantics.dispose();
  }
}

void main() {
  setUpAll(() async {
    await _loadFonts();
    await initializeTimeFormatting();
  });

  for (final scale in [1.0, 2.0]) {
    final density = scale.toInt();
    for (final section in CatalogSection.values) {
      testWidgets('${section.name} is accessible in RTL at ${density}x', (
        tester,
      ) async {
        await _render(tester, scale, CatalogSectionView(section));
        if (Platform.isWindows) {
          await expectLater(
            find.byKey(_capture),
            matchesGoldenFile('goldens/${section.name}_rtl_$density.png'),
          );
        }
      });
    }
    testWidgets('modal content fits in RTL at ${density}x', (tester) async {
      await _render(
        tester,
        scale,
        Builder(
          builder: (context) {
            final l10n = AppLocalizations.of(context)!;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                AppBottomSheet(
                  title: l10n.designDemoTitle,
                  subtitle: l10n.designDemoDescription,
                  child: Text(l10n.designDemoService),
                ),
                SizedBox(
                  height: scale > 1 ? 410 : 320,
                  child: ConfirmDialog(
                    title: l10n.designDemoConfirm,
                    message: l10n.designDemoDescription,
                    confirmLabel: l10n.designSave,
                    cancelLabel: l10n.designCancel,
                    reasonLabel: l10n.designReason,
                  ),
                ),
                SizedBox(
                  height: 270,
                  child: Lightbox(
                    content: const ArchImage(width: 130, height: 150),
                    description: l10n.designDemoLook,
                    closeLabel: l10n.designClose,
                  ),
                ),
              ],
            );
          },
        ),
      );
      if (Platform.isWindows) {
        await expectLater(
          find.byKey(_capture),
          matchesGoldenFile('goldens/modals_rtl_$density.png'),
        );
      }
    });
  }
}
