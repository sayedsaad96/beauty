import 'package:beauty/app/app.dart';
import 'package:beauty/core/flags/feature_flags.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/follow/presentation/follow_button.dart';
import 'package:beauty/features/follow/presentation/weekly_digest_section.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _wrap({required bool enabled, required Widget child}) {
  final cache =
      FeatureFlagsCache(
          load: () async => PublicSettings(
            flags: {'follow_and_digest': enabled},
            config: const {},
          ),
        )
        ..value = PublicSettings(
          flags: {'follow_and_digest': enabled},
          config: const {},
        );
  return ProviderScope(
    overrides: [featureFlagsProvider.overrideWith((ref) => cache)],
    child: MaterialApp(
      theme: AppTheme.light(),
      locale: const Locale('ar'),
      localizationsDelegates: appLocalizationDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: child),
    ),
  );
}

void main() {
  testWidgets(
    'AT-55 FollowButton and WeeklyDigestSection stay hidden when flag OFF',
    (tester) async {
      await tester.pumpWidget(
        _wrap(
          enabled: false,
          child: const Column(
            children: [
              FollowButton(brandId: 'brand-1'),
              WeeklyDigestSection(),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('متابعة'), findsNothing);
      expect(find.text('الملخص الأسبوعي للمتابَعات'), findsNothing);
    },
  );

  testWidgets(
    'AT-55 FollowButton toggles and WeeklyDigestSection opts in when flag ON',
    (tester) async {
      await tester.pumpWidget(
        _wrap(
          enabled: true,
          child: const Column(
            children: [
              FollowButton(brandId: 'brand-1'),
              WeeklyDigestSection(),
            ],
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('متابعة'));
      await tester.pumpAndSettle();
      expect(find.text('إلغاء المتابعة'), findsOneWidget);

      expect(find.text('الملخص الأسبوعي للمتابَعات'), findsOneWidget);
      expect(find.textContaining('ساعات الهدوء'), findsOneWidget);
      expect(find.textContaining('لا يعرض دليل الموديلز'), findsOneWidget);

      await tester.tap(find.byType(SwitchListTile));
      await tester.pumpAndSettle();
      expect(
        tester.widget<SwitchListTile>(find.byType(SwitchListTile)).value,
        isTrue,
      );
    },
  );
}
