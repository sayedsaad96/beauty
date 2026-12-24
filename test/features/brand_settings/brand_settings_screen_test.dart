import 'package:beauty/app/app.dart';
import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/brand_settings/data/brand_settings_repository.dart';
import 'package:beauty/features/brand_settings/domain/brand_settings_models.dart';
import 'package:beauty/features/brand_settings/presentation/brand_settings_screen.dart';
import 'package:beauty/features/share_links/presentation/share_link_screen.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeBrandSettingsRepo implements BrandSettingsRepository {
  _FakeBrandSettingsRepo(this.model);
  BrandSettingsModel model;
  int rotateCount = 0;

  @override
  Future<BrandSettingsModel> fetchSettings(String brandId) async => model;

  @override
  Future<Result<int, CommandError>> updateIdentity({
    required String brandId,
    required int expectedVersion,
    required Map<String, dynamic> fields,
    required String intentId,
  }) async => Result.success(expectedVersion + 1);

  @override
  Future<Result<int, CommandError>> setBrandPublished({
    required String brandId,
    required int expectedVersion,
    required bool publish,
    required String intentId,
  }) async => Result.success(expectedVersion + 1);

  @override
  Future<Result<int, CommandError>> publishPolicyVersion({
    required String brandId,
    required int freeCancelHours,
    required int freeRescheduleHours,
    String? depositInstructions,
    required String intentId,
  }) async => const Result.success(2);

  @override
  Future<Result<String, CommandError>> rotateShareLink({
    required String brandId,
    required String intentId,
  }) async {
    rotateCount += 1;
    return const Result.success('https://beauty.example/b/new-token');
  }
}

Widget _wrap(Widget child, BrandSettingsRepository repo) => ProviderScope(
  overrides: [brandSettingsRepositoryProvider.overrideWithValue(repo)],
  child: MaterialApp(
    theme: AppTheme.light(),
    locale: const Locale('ar'),
    localizationsDelegates: appLocalizationDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: child,
  ),
);

void main() {
  testWidgets('AT-05 keeps slug read-only after publish', (tester) async {
    final repo = _FakeBrandSettingsRepo(
      const BrandSettingsModel(
        id: 'brand-1',
        name: 'نور بيوتي',
        slug: 'noor-beauty',
        brandType: 'MAKEUP_ARTIST',
        brandStatus: 'PUBLISHED',
        trustStatus: 'NOT_REQUESTED',
        version: 2,
        isOwner: true,
        canManageSettings: true,
        canManageMedia: true,
        canManageServices: true,
        canManageResources: true,
        canManageTeam: true,
      ),
    );
    await tester.pumpWidget(
      _wrap(const BrandSettingsScreen(brandId: 'brand-1'), repo),
    );
    await tester.pumpAndSettle();

    final slugField = tester
        .widgetList<TextField>(find.byType(TextField))
        .elementAt(1);
    expect(slugField.enabled, isFalse);
    expect(find.textContaining('لا يمكن تعديل الرابط المخصّص'), findsOneWidget);
  });

  testWidgets('AT-05 shows RestrictedView when manager lacks settings access', (
    tester,
  ) async {
    final repo = _FakeBrandSettingsRepo(
      const BrandSettingsModel(
        id: 'brand-1',
        name: 'نور بيوتي',
        slug: 'noor-beauty',
        brandType: 'MAKEUP_ARTIST',
        brandStatus: 'PUBLISHED',
        trustStatus: 'NOT_REQUESTED',
        version: 2,
        isOwner: false,
        canManageSettings: false,
        canManageMedia: false,
        canManageServices: false,
        canManageResources: false,
        canManageTeam: false,
      ),
    );
    await tester.pumpWidget(
      _wrap(const BrandSettingsScreen(brandId: 'brand-1'), repo),
    );
    await tester.pumpAndSettle();

    expect(find.byType(TextField), findsNothing);
    expect(find.byType(RestrictedView), findsOneWidget);
  });

  testWidgets('AT-03 rotates brand share link', (tester) async {
    final repo = _FakeBrandSettingsRepo(
      const BrandSettingsModel(
        id: 'brand-1',
        name: 'نور بيوتي',
        slug: 'noor-beauty',
        brandType: 'MAKEUP_ARTIST',
        brandStatus: 'PUBLISHED',
        trustStatus: 'NOT_REQUESTED',
        version: 2,
        isOwner: true,
        canManageSettings: true,
        canManageMedia: true,
        canManageServices: true,
        canManageResources: true,
        canManageTeam: true,
        shareUrl: 'https://beauty.example/b/old-token',
      ),
    );
    await tester.pumpWidget(
      _wrap(const ShareLinkScreen(brandId: 'brand-1'), repo),
    );
    await tester.pumpAndSettle();

    expect(find.text('https://beauty.example/b/old-token'), findsOneWidget);
    await tester.tap(find.text('تجديد الرابط'));
    await tester.pumpAndSettle();
    expect(repo.rotateCount, 1);
    expect(find.text('https://beauty.example/b/new-token'), findsOneWidget);
  });
}
