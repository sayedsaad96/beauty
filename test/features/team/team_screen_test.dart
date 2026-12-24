import 'package:beauty/app/app.dart';
import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/team/data/team_repository.dart';
import 'package:beauty/features/team/domain/team_models.dart';
import 'package:beauty/features/team/presentation/team_screen.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeTeamRepo implements TeamRepository {
  _FakeTeamRepo({required this.isOwner, this.quotaExceeded = false});

  final bool isOwner;
  final bool quotaExceeded;
  List<String>? savedPermissions;
  String? revokedMembershipId;

  @override
  Future<TeamOverview> fetchTeam(String brandId) async => TeamOverview(
    brandId: brandId,
    isOwner: isOwner,
    branches: const {'br-1': 'فرع الزمالك'},
    members: isOwner
        ? const [
            TeamMemberItem(
              membershipId: 'm-owner',
              userId: 'u-owner',
              memberRole: 'OWNER',
              status: 'ACTIVE',
              permissionsByBranch: {},
            ),
            TeamMemberItem(
              membershipId: 'm-mgr',
              userId: 'u-mgr',
              memberRole: 'MANAGER',
              status: 'ACTIVE',
              permissionsByBranch: {
                'br-1': {'BOOKINGS_VIEW'},
              },
            ),
          ]
        : const [],
  );

  @override
  Future<Result<String, CommandError>> inviteMember({
    required String brandId,
    required String intentId,
  }) async => quotaExceeded
      ? const Result.failure(
          CommandError(
            code: 'QUOTA_EXCEEDED',
            messageKey: 'QUOTA_EXCEEDED',
            retryable: false,
          ),
        )
      : const Result.success('https://beauty.example/team/invite/abc123');

  @override
  Future<Result<int, CommandError>> setMemberAccess({
    required String brandId,
    required String membershipId,
    required String branchId,
    required List<String> permissions,
    required String intentId,
  }) async {
    savedPermissions = permissions;
    return const Result.success(2);
  }

  @override
  Future<Result<int, CommandError>> revokeMember({
    required String brandId,
    required String membershipId,
    required String intentId,
  }) async {
    revokedMembershipId = membershipId;
    return const Result.success(3);
  }
}

Widget _wrap(_FakeTeamRepo repo) => ProviderScope(
  overrides: [teamRepositoryProvider.overrideWithValue(repo)],
  child: MaterialApp(
    theme: AppTheme.light(),
    locale: const Locale('ar'),
    localizationsDelegates: appLocalizationDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: const TeamScreen(brandId: 'brand-1'),
  ),
);

void main() {
  testWidgets('AT-05 managers see RestrictedView on team screen', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(_FakeTeamRepo(isOwner: false)));
    await tester.pumpAndSettle();

    expect(find.byType(RestrictedView), findsOneWidget);
  });

  testWidgets('owner can generate manual invite link without SMS', (
    tester,
  ) async {
    await tester.pumpWidget(_wrap(_FakeTeamRepo(isOwner: true)));
    await tester.pumpAndSettle();

    expect(find.textContaining('ولا تُرسل رسائل نصية تلقائية'), findsOneWidget);
    await tester.tap(find.text('إنشاء رابط دعوة مدير'));
    await tester.pumpAndSettle();

    expect(find.text('رابط الدعوة جاهز للمشاركة'), findsOneWidget);
    expect(
      find.textContaining('https://beauty.example/team/invite/abc123'),
      findsOneWidget,
    );
  });

  testWidgets('owner can grant SIGN_COLLABORATION and handle quota error', (
    tester,
  ) async {
    final repo = _FakeTeamRepo(isOwner: true, quotaExceeded: true);
    await tester.pumpWidget(_wrap(repo));
    await tester.pumpAndSettle();

    await tester.tap(find.text('إنشاء رابط دعوة مدير'));
    await tester.pumpAndSettle();
    expect(find.textContaining('للحد الأقصى للمديرين'), findsOneWidget);

    final permsBtn = find.text('تعديل الصلاحيات');
    await tester.ensureVisible(permsBtn);
    await tester.tap(permsBtn);
    await tester.pumpAndSettle();

    final signTile = find.text('SIGN_COLLABORATION');
    await tester.ensureVisible(signTile);
    await tester.tap(signTile);
    await tester.pumpAndSettle();

    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();
    expect(repo.savedPermissions, contains('SIGN_COLLABORATION'));
  });
}
