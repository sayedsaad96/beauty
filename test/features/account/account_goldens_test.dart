import 'dart:io';

import 'package:beauty/app/app.dart' show appLocalizationDelegates;
import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/core/time/cairo_time.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/account/data/account_repository.dart';
import 'package:beauty/features/account/domain/account_models.dart';
import 'package:beauty/features/account/presentation/account_deletion_screen.dart';
import 'package:beauty/features/account/presentation/edit_profile_screen.dart';
import 'package:beauty/features/account/presentation/help_support_screen.dart';
import 'package:beauty/features/account/presentation/phone_change_screen.dart';
import 'package:beauty/features/auth/domain/auth_models.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _capture = ValueKey('account-golden-capture');

class _StubAccountRepo implements AccountRepository {
  @override
  Future<AccountProfile> fetchProfile() async => const AccountProfile(
    userId: 'u1',
    version: 1,
    displayName: 'ليلى عبد الحميد',
    phoneE164: '+201012345678',
  );

  @override
  Future<Result<bool, AuthOtpError>> sendPhoneChangeReauth() async =>
      const Result.success(true);
  @override
  Future<Result<bool, AuthOtpError>> verifyPhoneChangeReauth(
    String code,
  ) async => const Result.success(true);
  @override
  Future<Result<bool, AuthOtpError>> initiatePhoneChange(
    String newPhoneE164,
  ) async => const Result.success(true);

  @override
  Future<Result<int, CommandError>> requestAccountDeletion({
    required String intentId,
    int? expectedVersion,
  }) async => const Result.success(2);

  @override
  Future<Result<int, CommandError>> requestDataExport({
    required String intentId,
  }) async => const Result.success(1);

  @override
  Future<Result<int, CommandError>> updateDisplayName({
    required String displayName,
    required String intentId,
    int? expectedVersion,
  }) async => const Result.success(2);

  @override
  Future<Result<bool, AuthOtpError>> verifyPhoneChange({
    required String newPhoneE164,
    required String code,
  }) async => const Result.success(true);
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

  final screens = <(String, Widget Function())>[
    ('edit_profile', () => const EditProfileScreen()),
    ('phone_change', () => const PhoneChangeScreen()),
    ('account_deletion', () => const AccountDeletionScreen()),
    ('help_support', () => const HelpSupportScreen()),
  ];

  for (final (name, builder) in screens) {
    testWidgets('$name is accessible in RTL and matches golden', (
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
            accountRepositoryProvider.overrideWithValue(_StubAccountRepo()),
          ],
          child: MaterialApp(
            debugShowCheckedModeBanner: false,
            theme: AppTheme.light(),
            locale: const Locale('ar'),
            localizationsDelegates: appLocalizationDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: RepaintBoundary(key: _capture, child: builder()),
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
          matchesGoldenFile('goldens/${name}_rtl.png'),
        );
      }
      semantics.dispose();
    });
  }
}
