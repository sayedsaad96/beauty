import 'package:beauty/app/app.dart';
import 'package:beauty/core/flags/feature_flags.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/discovery/featured/presentation/featured_placement_badge.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

Widget _wrap({required bool enabled, required bool isFeatured}) {
  final cache =
      FeatureFlagsCache(
          load: () async => PublicSettings(
            flags: {'featured_placement': enabled},
            config: const {},
          ),
        )
        ..value = PublicSettings(
          flags: {'featured_placement': enabled},
          config: const {},
        );
  return ProviderScope(
    overrides: [featureFlagsProvider.overrideWith((ref) => cache)],
    child: MaterialApp(
      theme: AppTheme.light(),
      locale: const Locale('ar'),
      localizationsDelegates: appLocalizationDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(body: FeaturedPlacementBadge(isFeatured: isFeatured)),
    ),
  );
}

void main() {
  testWidgets('AT-47 hides label when featured_placement flag is OFF', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(enabled: false, isFeatured: true));
    await tester.pumpAndSettle();
    expect(find.text('مُروَّج / إعلان'), findsNothing);
  });

  testWidgets('AT-47 displays labelled ad disclosure when flag is ON', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(enabled: true, isFeatured: true));
    await tester.pumpAndSettle();
    expect(find.text('مُروَّج / إعلان'), findsOneWidget);
  });
}
