import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ManagedServiceReviewItem {
  const ManagedServiceReviewItem({
    required this.id,
    required this.branchId,
    required this.rating,
    required this.authorName,
    this.body,
    this.replyBody,
  });

  final String id;
  final String branchId;
  final int rating;
  final String authorName;
  final String? body;
  final String? replyBody;
}

class ReviewsManageOverview {
  const ReviewsManageOverview({
    required this.brandId,
    required this.canReply,
    required this.reviews,
  });

  final String brandId;
  final bool canReply;
  final List<ManagedServiceReviewItem> reviews;
}

abstract interface class ReviewsManageRepository {
  Future<ReviewsManageOverview> fetchReviews(String brandId);
  Future<Result<String, CommandError>> replyToReview({
    required String reviewId,
    required String body,
    required String intentId,
  });
}

final reviewsManageRepositoryProvider = Provider<ReviewsManageRepository>(
  (ref) =>
      SupabaseReviewsManageRepository(ref, ref.watch(supabaseClientProvider)),
);

class SupabaseReviewsManageRepository implements ReviewsManageRepository {
  SupabaseReviewsManageRepository(this._ref, this._client);

  final Ref _ref;
  final SupabaseClient _client;

  @override
  Future<ReviewsManageOverview> fetchReviews(String brandId) async {
    final uid = _client.auth.currentUser?.id;
    final memRows = await _client
        .from('brand_memberships')
        .select('id,user_id,member_role')
        .eq('brand_id', brandId)
        .eq('status', 'ACTIVE');
    final myMem = memRows.where((r) => r['user_id'] == uid).firstOrNull;
    var canReply = myMem?['member_role'] == 'OWNER';
    if (!canReply && myMem != null) {
      final perms = await _client
          .from('branch_permissions')
          .select('permission')
          .eq('membership_id', myMem['id'] as String)
          .eq('permission', 'REVIEWS_REPLY');
      canReply = perms.isNotEmpty;
    }

    final rows = await _client
        .from('v_public_service_reviews')
        .select('id,branch_id,rating,body,author_name,reply_body')
        .eq('brand_id', brandId)
        .order('created_at', ascending: false);

    return ReviewsManageOverview(
      brandId: brandId,
      canReply: canReply,
      reviews: rows
          .map(
            (r) => ManagedServiceReviewItem(
              id: r['id'] as String,
              branchId: r['branch_id'] as String? ?? '',
              rating: (r['rating'] as num?)?.toInt() ?? 0,
              authorName: r['author_name'] as String? ?? 'عميلة موثّقة',
              body: r['body'] as String?,
              replyBody: r['reply_body'] as String?,
            ),
          )
          .toList(),
    );
  }

  @override
  Future<Result<String, CommandError>> replyToReview({
    required String reviewId,
    required String body,
    required String intentId,
  }) async {
    final res = await _ref
        .read(commandClientProvider)
        .send(
          'review.reply',
          {'body': body.trim()},
          aggregateId: reviewId,
          intentId: intentId,
        );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.entityId);
  }
}
