import 'package:beauty/app/app.dart';
import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/reviews_manage/data/reviews_manage_repository.dart';
import 'package:beauty/features/reviews_manage/presentation/reviews_manage_screen.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeReviewsManageRepo implements ReviewsManageRepository {
  _FakeReviewsManageRepo({required this.canReply});

  final bool canReply;
  String? repliedBody;

  @override
  Future<ReviewsManageOverview> fetchReviews(String brandId) async =>
      ReviewsManageOverview(
        brandId: brandId,
        canReply: canReply,
        reviews: const [
          ManagedServiceReviewItem(
            id: 'r-1',
            branchId: 'br-1',
            rating: 5,
            authorName: 'ندى م.',
            body: 'شغل ممتاز جداً',
          ),
        ],
      );

  @override
  Future<Result<String, CommandError>> replyToReview({
    required String reviewId,
    required String body,
    required String intentId,
  }) async {
    repliedBody = body;
    return Result.success(reviewId);
  }
}

void main() {
  testWidgets('AT-38 enforces REVIEWS_REPLY and offers no delete/hide action', (
    tester,
  ) async {
    final repo = _FakeReviewsManageRepo(canReply: true);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [reviewsManageRepositoryProvider.overrideWithValue(repo)],
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('ar'),
          localizationsDelegates: appLocalizationDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const ReviewsManageScreen(brandId: 'b-1'),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.textContaining('حذف'), findsNothing);
    expect(find.textContaining('إخفاء'), findsNothing);
    await tester.tap(find.text('رد على التقييم'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'شكراً لكِ!');
    await tester.tap(find.text('حفظ'));
    await tester.pumpAndSettle();
    expect(repo.repliedBody, 'شكراً لكِ!');
  });
}
