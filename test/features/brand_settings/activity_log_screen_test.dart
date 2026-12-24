import 'package:beauty/app/app.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/brand_settings/data/brand_activity_repository.dart';
import 'package:beauty/features/brand_settings/presentation/activity_log_screen.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeActivityRepo implements BrandActivityRepository {
  _FakeActivityRepo(this.data);

  final BrandActivityData data;

  @override
  Future<BrandActivityData> fetchActivity(String brandId) async => data;
}

void main() {
  testWidgets('AT-05 managers see RestrictedView on activity log', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          brandActivityRepositoryProvider.overrideWithValue(
            _FakeActivityRepo(
              const BrandActivityData(isOwner: false, entries: []),
            ),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('ar'),
          localizationsDelegates: appLocalizationDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const BrandActivityLogScreen(brandId: 'b-1'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(RestrictedView), findsOneWidget);
  });

  testWidgets('AT-05 owner sees filtered PII-minimized activity entries', (
    tester,
  ) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          brandActivityRepositoryProvider.overrideWithValue(
            _FakeActivityRepo(
              BrandActivityData(
                isOwner: true,
                entries: [
                  BrandActivityEntry(
                    id: 'a-1',
                    actorName: 'سارة',
                    actionCode: 'PRICE_UPDATED',
                    targetType: 'branch_service',
                    createdAt: DateTime.utc(2026, 12, 24),
                  ),
                ],
              ),
            ),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('ar'),
          localizationsDelegates: appLocalizationDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const BrandActivityLogScreen(brandId: 'b-1'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('PRICE_UPDATED'), findsWidgets);
    expect(find.textContaining('+20'), findsNothing);
  });
}
