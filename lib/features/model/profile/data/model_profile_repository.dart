import 'dart:typed_data';

import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:beauty/features/portfolio_manage/data/portfolio_manage_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ModelProfileData {
  const ModelProfileData({
    required this.userId,
    required this.displayName,
    required this.version,
    this.bio,
    this.workTypes = const [],
    this.compensationPreference,
    this.eligibilityState = 'PENDING_REVIEW',
    this.verificationStatus,
    this.phoneVerified = false,
    this.directoryVisible = false,
  });

  final String userId;
  final String displayName;
  final int version;
  final String? bio;
  final List<String> workTypes;
  final String? compensationPreference;
  final String eligibilityState;
  final String? verificationStatus;
  final bool phoneVerified;
  final bool directoryVisible;
}

class ModelPortfolioItemData {
  const ModelPortfolioItemData({
    required this.id,
    required this.mediaAssetId,
    required this.version,
    this.caption,
    this.workType,
    this.sort = 0,
    this.isHidden = false,
    this.source = 'SELF',
  });

  final String id;
  final String mediaAssetId;
  final int version;
  final String? caption;
  final String? workType;
  final int sort;
  final bool isHidden;
  final String source;

  bool get isFromCollaboration => source == 'COLLABORATION';
}

class ModelOpenCallData {
  const ModelOpenCallData({
    this.isActive = false,
    this.projectTypes = const [],
    this.availabilityNote,
    this.compensationType,
    this.bio,
  });

  final bool isActive;
  final List<String> projectTypes;
  final String? availabilityNote;
  final String? compensationType;
  final String? bio;
}

abstract interface class ModelProfileRepository {
  Future<ModelProfileData> fetchProfile();

  Future<Result<int, CommandError>> updateProfile({
    required ModelProfileData current,
    required String displayName,
    String? bio,
    required List<String> workTypes,
    String? compensationPreference,
    required bool directoryVisible,
    required String intentId,
  });

  Future<Result<String, CommandError>> createShareLink({
    required String userId,
    required String intentId,
  });

  Future<List<ModelPortfolioItemData>> fetchPortfolio();

  Future<Result<String, CommandError>> uploadAndAddPortfolioItem({
    required Uint8List sourceBytes,
    required int width,
    required int height,
    String? caption,
    required String intentId,
  });

  Future<Result<int, CommandError>> togglePortfolioHidden({
    required ModelPortfolioItemData item,
    required bool hidden,
    required String intentId,
  });

  Future<ModelOpenCallData> fetchOpenCall();

  Future<Result<String, CommandError>> saveOpenCall({
    required ModelOpenCallData data,
    required String intentId,
  });
}

final modelProfileRepositoryProvider = Provider<ModelProfileRepository>(
  (ref) =>
      SupabaseModelProfileRepository(ref.watch(supabaseClientProvider), ref),
);

final class SupabaseModelProfileRepository implements ModelProfileRepository {
  SupabaseModelProfileRepository(this._client, this._ref);

  final SupabaseClient _client;
  final Ref _ref;

  @override
  Future<ModelProfileData> fetchProfile() async {
    final userId = _client.auth.currentUser?.id ?? '';
    final row = await _client
        .from('model_profiles')
        .select('*')
        .eq('user_id', userId)
        .single();
    String? verStatus;
    var phoneVer = false;
    try {
      final cap = await _client
          .from('v_my_capabilities')
          .select('verification_status,phone_verified')
          .limit(1);
      if (cap.isNotEmpty) {
        verStatus = cap.first['verification_status'] as String?;
        phoneVer = cap.first['phone_verified'] == true;
      }
    } catch (_) {
      verStatus = null;
    }
    return ModelProfileData(
      userId: userId,
      displayName: row['display_name'] as String? ?? '',
      version: (row['version'] as num?)?.toInt() ?? 1,
      bio: row['bio'] as String?,
      workTypes: (row['work_types'] as List<dynamic>? ?? const [])
          .whereType<String>()
          .toList(growable: false),
      compensationPreference: row['compensation_preference'] as String?,
      eligibilityState: row['eligibility_state'] as String? ?? 'PENDING_REVIEW',
      verificationStatus: verStatus,
      phoneVerified: phoneVer,
      directoryVisible: row['directory_visible'] == true,
    );
  }

  @override
  Future<Result<int, CommandError>> updateProfile({
    required ModelProfileData current,
    required String displayName,
    String? bio,
    required List<String> workTypes,
    String? compensationPreference,
    required bool directoryVisible,
    required String intentId,
  }) async {
    final res = await _ref
        .read(commandClientProvider)
        .send(
          'model.updateProfile',
          {
            'display_name': displayName.trim(),
            'bio': bio?.trim().isEmpty == true ? null : bio?.trim(),
            'work_types': workTypes,
            'compensation_preference': compensationPreference,
            'directory_visible': directoryVisible,
          },
          aggregateId: current.userId,
          expectedVersion: current.version,
          intentId: intentId,
        );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.version);
  }

  @override
  Future<Result<String, CommandError>> createShareLink({
    required String userId,
    required String intentId,
  }) async {
    final res = await _ref.read(commandClientProvider).send(
      'share.createLink',
      {'target_type': 'MODEL_PROFILE', 'target_id': userId},
      intentId: intentId,
    );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.nextAction ?? '');
  }

  @override
  Future<List<ModelPortfolioItemData>> fetchPortfolio() async {
    final userId = _client.auth.currentUser?.id ?? '';
    final rows = await _client
        .from('model_portfolio_items')
        .select('*')
        .eq('model_user_id', userId)
        .order('sort');
    return rows
        .map(
          (r) => ModelPortfolioItemData(
            id: r['id'] as String? ?? '',
            mediaAssetId: r['media_asset_id'] as String? ?? '',
            version: (r['version'] as num?)?.toInt() ?? 1,
            caption: r['caption'] as String?,
            workType: r['work_type'] as String?,
            sort: (r['sort'] as num?)?.toInt() ?? 0,
            isHidden: r['is_hidden'] == true,
            source: r['source'] as String? ?? 'SELF',
          ),
        )
        .toList(growable: false);
  }

  @override
  Future<Result<String, CommandError>> uploadAndAddPortfolioItem({
    required Uint8List sourceBytes,
    required int width,
    required int height,
    String? caption,
    required String intentId,
  }) async {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      return const Result.failure(
        CommandError(
          code: 'UNAUTHENTICATED',
          messageKey: 'AUTH_REQUIRED',
          retryable: false,
        ),
      );
    }
    final compressed = await _ref
        .read(imageCompressorProvider)
        .compress(
          sourceBytes: sourceBytes,
          sourceWidth: width,
          sourceHeight: height,
        );
    final reqRes = await _ref.read(commandClientProvider).send(
      'media.requestUpload',
      {
        'owner_type': 'MODEL',
        'owner_id': userId,
        'mime': compressed.mimeType,
        'bytes': compressed.fullBytes.length,
      },
      intentId: '$intentId-req',
    );
    if (!reqRes.isSuccess) return Result.failure(reqRes.error!);
    final mediaId = reqRes.value!.entityId;
    final urls = parseUploadUrls(reqRes.value!.nextAction);
    final uploader = _ref.read(mediaUploaderProvider);
    await uploader.putBytes(
      url: urls.fullUrl,
      bytes: compressed.fullBytes,
      mimeType: compressed.mimeType,
    );
    await uploader.putBytes(
      url: urls.thumbUrl,
      bytes: compressed.thumbnailBytes,
      mimeType: compressed.mimeType,
    );
    final finRes = await _ref
        .read(commandClientProvider)
        .send(
          'media.finalize',
          const {},
          aggregateId: mediaId,
          intentId: '$intentId-fin',
        );
    if (!finRes.isSuccess) return Result.failure(finRes.error!);
    final upsertRes = await _ref.read(commandClientProvider).send(
      'model.portfolioUpsert',
      {
        'media_asset_id': mediaId,
        if (caption != null && caption.trim().isNotEmpty)
          'caption': caption.trim(),
      },
      intentId: '$intentId-up',
    );
    if (!upsertRes.isSuccess) return Result.failure(upsertRes.error!);
    return Result.success(upsertRes.value!.entityId);
  }

  @override
  Future<Result<int, CommandError>> togglePortfolioHidden({
    required ModelPortfolioItemData item,
    required bool hidden,
    required String intentId,
  }) async {
    final res = await _ref
        .read(commandClientProvider)
        .send(
          'model.portfolioUpsert',
          {'media_asset_id': item.mediaAssetId, 'is_hidden': hidden},
          aggregateId: item.id,
          expectedVersion: item.version,
          intentId: intentId,
        );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.version);
  }

  @override
  Future<ModelOpenCallData> fetchOpenCall() async {
    final userId = _client.auth.currentUser?.id ?? '';
    final rows = await _client
        .from('model_open_calls')
        .select('*')
        .eq('model_user_id', userId)
        .limit(1);
    if (rows.isEmpty) return const ModelOpenCallData();
    final r = rows.first;
    return ModelOpenCallData(
      isActive: r['is_active'] == true,
      projectTypes: (r['project_types'] as List<dynamic>? ?? const [])
          .whereType<String>()
          .toList(growable: false),
      availabilityNote: r['availability_note'] as String?,
      compensationType: r['compensation_type'] as String?,
      bio: r['bio'] as String?,
    );
  }

  @override
  Future<Result<String, CommandError>> saveOpenCall({
    required ModelOpenCallData data,
    required String intentId,
  }) async {
    final res = await _ref.read(commandClientProvider).send(
      'model.setOpenCall',
      {
        'is_active': data.isActive,
        'project_types': data.projectTypes,
        'availability_note': data.availabilityNote,
        'compensation_type': data.compensationType,
        'bio': data.bio,
      },
      intentId: intentId,
    );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.state);
  }
}
