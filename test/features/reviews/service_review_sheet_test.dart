import 'package:beauty/app/app.dart';
import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/reviews/data/reviews_repository.dart';
import 'package:beauty/features/reviews/presentation/report_review_dialog.dart';
import 'package:beauty/features/reviews/presentation/submit_service_review_sheet.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeReviewsRepo implements ReviewsRepository {
  int? submittedRating;
  String? submittedBody;
  String? reportedReason;

  @override
  Future<Result<String, CommandError>> submitServiceReview({
    required String bookingId,
    required int rating,
    String? body,
    required String intentId,
  }) async {
    submittedRating = rating;
    submittedBody = body;
    return const Result.success('rev-1');
  }

  @override
  Future<Result<String, CommandError>> reportReview({
    required String reviewId,
    required String reasonCode,
    String? note,
    required String intentId,
  }) async {
    reportedReason = reasonCode;
    return const Result.success('rep-1');
  }
}

void main() {
  testWidgets('AT-38 submits verified service review rating and body', (
    tester,
  ) async {
    final repo = _FakeReviewsRepo();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [reviewsRepositoryProvider.overrideWithValue(repo)],
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('ar'),
          localizationsDelegates: appLocalizationDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(
            body: SubmitServiceReviewSheet(bookingId: 'bk-1'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'تجربة رائعة جداً');
    await tester.tap(find.text('إرسال التقييم'));
    await tester.pumpAndSettle();

    expect(repo.submittedRating, 5);
    expect(repo.submittedBody, 'تجربة رائعة جداً');
  });

  testWidgets('reports a service review with canonical reason code', (
    tester,
  ) async {
    final repo = _FakeReviewsRepo();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [reviewsRepositoryProvider.overrideWithValue(repo)],
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('ar'),
          localizationsDelegates: appLocalizationDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const Scaffold(body: ReportReviewDialog(reviewId: 'rev-1')),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('إرسال البلاغ'));
    await tester.pumpAndSettle();
    expect(repo.reportedReason, 'FAKE_REVIEW');
  });
}
