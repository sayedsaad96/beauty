import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

abstract interface class PortfolioVideoRepository {
  Future<Result<String, CommandError>> validateVideo({
    required int durationSeconds,
    required int sizeBytes,
    required String mimeType,
    required String posterMediaId,
    required String intentId,
  });
}

class SupabasePortfolioVideoRepository implements PortfolioVideoRepository {
  const SupabasePortfolioVideoRepository(this._ref);

  final Ref _ref;

  @override
  Future<Result<String, CommandError>> validateVideo({
    required int durationSeconds,
    required int sizeBytes,
    required String mimeType,
    required String posterMediaId,
    required String intentId,
  }) async {
    final res = await _ref.read(commandClientProvider).send(
      'portfolio.validateVideo',
      {
        'duration_seconds': durationSeconds,
        'size_bytes': sizeBytes,
        'mime_type': mimeType,
        'poster_media_id': posterMediaId,
      },
      intentId: intentId,
    );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.state);
  }
}

final portfolioVideoRepositoryProvider = Provider<PortfolioVideoRepository?>((
  ref,
) {
  try {
    // Ensure Supabase client is initialized before returning a live repository.
    ref.watch(supabaseClientProvider);
    return SupabasePortfolioVideoRepository(ref);
  } catch (_) {
    return null;
  }
});
