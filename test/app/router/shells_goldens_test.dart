import 'dart:io';

import 'package:beauty/app/app.dart' show appLocalizationDelegates;
import 'package:beauty/core/time/cairo_time.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/account/presentation/account_hub_screen.dart';
import 'package:beauty/features/auth/data/auth_repository.dart';
import 'package:beauty/features/auth/domain/auth_models.dart';
import 'package:beauty/features/role_switch/data/capabilities_repository.dart';
import 'package:beauty/features/role_switch/domain/capabilities.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _capture = ValueKey('router-golden-capture');

class _StubCapabilitiesRepo implements CapabilitiesRepository {
  const _StubCapabilitiesRepo(this.capabilities);
  final UserCapabilities capabilities;

  @override
  Future<UserCapabilities> fetchCapabilities() async => capabilities;
}

class _StubExperienceStore implements LocalExperienceStore {
  @override
  Future<void> clear() async {}

  @override
  Future<ActiveExperienceSelection?> read() async => null;

  @override
  Future<void> write(ActiveExperienceSelection selection) async {}
}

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

void main() {
  setUpAll(() async {
    await initializeTimeFormatting();
    await _loadFonts();
  });

  testWidgets('Account hub is accessible in RTL and matches golden', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 780);
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          capabilitiesRepositoryProvider.overrideWithValue(
            const _StubCapabilitiesRepo(
              UserCapabilities(isAuthenticated: true, isClient: true),
            ),
          ),
          localExperienceStoreProvider.overrideWithValue(
            _StubExperienceStore(),
          ),
          currentAuthSessionProvider.overrideWithValue(
            const AuthSessionSummary(userId: 'u1', phoneE164: '+201012345678'),
          ),
        ],
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          locale: const Locale('ar'),
          localizationsDelegates: appLocalizationDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: RepaintBoundary(
            key: _capture,
            child: AccountHubScreen(
              onSignIn: () {},
              onExperienceSelected: (_) {},
              onAddBrand: () {},
              onAddModel: () {},
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      Directionality.of(tester.element(find.byKey(_capture))),
      TextDirection.rtl,
    );
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    if (Platform.isWindows) {
      await expectLater(
        find.byKey(_capture),
        matchesGoldenFile('goldens/account_hub_rtl.png'),
      );
    }
    semantics.dispose();
  });
}
