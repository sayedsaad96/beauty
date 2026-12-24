import 'package:beauty/app/app.dart';
import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/safety/data/safety_repository.dart';
import 'package:beauty/features/safety/domain/safety_models.dart';
import 'package:beauty/features/safety/presentation/appeal_screen.dart';
import 'package:beauty/features/safety/presentation/blocked_accounts_screen.dart';
import 'package:beauty/features/safety/presentation/report_sheet.dart';
import 'package:beauty/features/safety/presentation/safety_center_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeSafetyRepo implements SafetyRepository {
  String? lastReason;
  String? lastUnblocked;
  String? lastAppeal;

  @override
  Future<Result<String, CommandError>> submitReport({
    required String targetType,
    required String targetId,
    required String reasonCode,
    String? note,
    required String intentId,
  }) async {
    lastReason = reasonCode;
    return const Result.success('SUBMITTED');
  }

  @override
  Future<Result<String, CommandError>> block({
    required String targetType,
    required String targetId,
    required String intentId,
  }) async => const Result.success('BLOCKED');

  @override
  Future<Result<String, CommandError>> unblock({
    required String targetType,
    required String targetId,
    required String intentId,
  }) async {
    lastUnblocked = targetId;
    return const Result.success('UNBLOCKED');
  }

  @override
  Future<Result<String, CommandError>> submitAppeal({
    required String decisionId,
    required String note,
    required String intentId,
  }) async {
    lastAppeal = note;
    return const Result.success('APPEAL_OPENED');
  }

  @override
  Future<List<MyReportItem>> fetchMyReports() async => const [];

  @override
  Future<List<MyDecisionItem>> fetchMyDecisions() async => const [
    MyDecisionItem(
      id: 'dec-1',
      caseCode: 'CASE-101',
      decisionCode: 'RESTRICTED',
      decisionReason: 'سبب واضح',
    ),
  ];

  @override
  Future<List<BlockedUserItem>> fetchBlockedUsers() async => [
    BlockedUserItem(
      blockedUserId: 'u-blocked',
      createdAt: DateTime.utc(2026, 12, 24),
    ),
  ];
}

Widget _app(_FakeSafetyRepo repo, Widget child) => ProviderScope(
  overrides: [safetyRepositoryProvider.overrideWithValue(repo)],
  child: MaterialApp(
    theme: AppTheme.light(),
    locale: const Locale('ar'),
    localizationsDelegates: appLocalizationDelegates,
    supportedLocales: const [Locale('ar')],
    home: Directionality(textDirection: TextDirection.rtl, child: child),
  ),
);

void main() {
  test('HOME_VISIT_SAFETY is only offered for BOOKING targets', () {
    expect(safetyReasonsForTarget('BOOKING'), contains('HOME_VISIT_SAFETY'));
    expect(
      safetyReasonsForTarget('CASTING'),
      isNot(contains('HOME_VISIT_SAFETY')),
    );
  });

  testWidgets('AT-35 safety center has zero simulate-decision controls', (
    tester,
  ) async {
    await tester.pumpWidget(
      _app(_FakeSafetyRepo(), const SafetyCenterScreen()),
    );
    await tester.pumpAndSettle();

    expect(find.text('قواعد السلامة والخصوصية'), findsOneWidget);
    expect(find.textContaining('محاكاة'), findsNothing);
  });

  testWidgets('AT-35 report sheet submits reason code for booking safety', (
    tester,
  ) async {
    final repo = _FakeSafetyRepo();
    await tester.pumpWidget(
      _app(
        repo,
        const Scaffold(
          body: ReportSheet(
            targetType: 'BOOKING',
            targetId: 'b-1',
            initialReasonCode: 'HOME_VISIT_SAFETY',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('إرسال البلاغ'));
    await tester.pumpAndSettle();
    expect(repo.lastReason, 'HOME_VISIT_SAFETY');
  });

  testWidgets('AT-35 blocked list unblocks and appeal screen submits appeal', (
    tester,
  ) async {
    final repo = _FakeSafetyRepo();
    await tester.pumpWidget(_app(repo, const BlockedAccountsScreen()));
    await tester.pumpAndSettle();

    await tester.tap(find.text('إلغاء الحظر'));
    await tester.pumpAndSettle();
    expect(repo.lastUnblocked, 'u-blocked');

    await tester.pumpWidget(_app(repo, const AppealScreen()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('تقديم اعتراض'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'أطلب مراجعة القرار');
    await tester.tap(find.text('إرسال البلاغ'));
    await tester.pumpAndSettle();
    expect(repo.lastAppeal, 'أطلب مراجعة القرار');
  });
}
