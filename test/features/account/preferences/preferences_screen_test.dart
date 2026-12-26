import 'package:beauty/app/app.dart';
import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/account/preferences/data/preferences_repository.dart';
import 'package:beauty/features/account/preferences/presentation/preferences_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakePreferencesRepo implements PreferencesRepository {
  EngagementPreferencesData? lastSaved;

  @override
  Future<EngagementPreferencesData> fetchPreferences({
    String locale = 'ar',
  }) async => const EngagementPreferencesData(
    version: 2,
    collaborationOperational: true,
    marketingOptIn: false,
  );

  @override
  Future<Result<int, CommandError>> updatePreferences({
    required EngagementPreferencesData data,
    required String intentId,
  }) async {
    lastSaved = data;
    return const Result.success(3);
  }
}

void main() {
  testWidgets(
    'AT-55 locks mandatory booking and safety switches ON and discloses V1 marketing',
    (tester) async {
      final repo = _FakePreferencesRepo();
      await tester.pumpWidget(
        ProviderScope(
          overrides: [preferencesRepositoryProvider.overrideWithValue(repo)],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('ar'),
            localizationsDelegates: appLocalizationDelegates,
            supportedLocales: const [Locale('ar')],
            home: const Directionality(
              textDirection: TextDirection.rtl,
              child: PreferencesScreen(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final tiles = tester
          .widgetList<SwitchListTile>(find.byType(SwitchListTile))
          .toList();
      expect(tiles[0].value, isTrue);
      expect(tiles[0].onChanged, isNull);
      expect(tiles[1].value, isTrue);
      expect(tiles[1].onChanged, isNull);
      expect(
        find.text(
          'لا تُرسل أي رسائل تسويقية في الإصدار الحالي حتى لو تم تفعيل هذا الخيار.',
        ),
        findsOneWidget,
      );
    },
  );
}
