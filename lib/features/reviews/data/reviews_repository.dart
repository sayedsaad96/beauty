import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

abstract interface class ReviewsRepository {
  Future<Result<String, CommandError>> submitServiceReview({
    required String bookingId,
    required int rating,
    String? body,
    required String intentId,
  });

  Future<Result<String, CommandError>> reportReview({
    required String reviewId,
    required String reasonCode,
    String? note,
    required String intentId,
  });
}

final reviewsRepositoryProvider = Provider<ReviewsRepository>(
  (ref) => SupabaseReviewsRepository(ref),
);

class SupabaseReviewsRepository implements ReviewsRepository {
  SupabaseReviewsRepository(this._ref);

  final Ref _ref;

  @override
  Future<Result<String, CommandError>> submitServiceReview({
    required String bookingId,
    required int rating,
    String? body,
    required String intentId,
  }) async {
    final trimmed = body?.trim();
    final res = await _ref
        .read(commandClientProvider)
        .send(
          'review.submitService',
          {
            'rating': rating,
            if (trimmed != null && trimmed.isNotEmpty) 'body': trimmed,
          },
          aggregateId: bookingId,
          intentId: intentId,
        );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.entityId);
  }

  @override
  Future<Result<String, CommandError>> reportReview({
    required String reviewId,
    required String reasonCode,
    String? note,
    required String intentId,
  }) async {
    final trimmed = note?.trim();
    final res = await _ref
        .read(commandClientProvider)
        .send(
          'review.report',
          {
            'reason_code': reasonCode,
            if (trimmed != null && trimmed.isNotEmpty) 'note': trimmed,
          },
          aggregateId: reviewId,
          intentId: intentId,
        );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.entityId);
  }
}
