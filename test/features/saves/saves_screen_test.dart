import 'package:beauty/app/app.dart';
import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/saves/data/saves_repository.dart';
import 'package:beauty/features/saves/domain/saves_models.dart';
import 'package:beauty/features/saves/presentation/saves_screen.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeSavesRepo implements SavesRepository {
  _FakeSavesRepo({required this.items, this.failRemove = false});

  final List<SavedItemModel> items;
  final bool failRemove;

  @override
  bool get isAuthenticated => true;

  @override
  Future<List<SavedItemModel>> fetchMySaves() async => items;

  @override
  Future<List<RecentlyViewedItem>> loadRecentlyViewed() async => const [];

  @override
  Future<Result<bool, CommandError>> setSaved({
    required String targetType,
    required String targetId,
    required bool saved,
    required String intentId,
  }) async => failRemove
      ? const Result.failure(
          CommandError(
            code: 'NETWORK_ERROR',
            messageKey: 'NETWORK_ERROR',
            retryable: true,
          ),
        )
      : Result.success(saved);
}

void main() {
  testWidgets(
    'AT-51 renders unavailable saved items and rolls back optimistic removal on failure',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            savesRepositoryProvider.overrideWithValue(
              _FakeSavesRepo(
                failRemove: true,
                items: const [
                  SavedItemModel(
                    targetType: 'LOOK',
                    targetId: 'l-old',
                    available: false,
                  ),
                ],
              ),
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light(),
            locale: const Locale('ar'),
            localizationsDelegates: appLocalizationDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: const SavesScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('لم يعد متاحًا'), findsOneWidget);
      await tester.tap(find.text('إزالة'));
      await tester.pumpAndSettle();
      // Rolled back after error
      expect(find.text('لم يعد متاحًا'), findsOneWidget);
    },
  );
}
