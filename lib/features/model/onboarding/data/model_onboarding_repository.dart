import 'dart:typed_data';

import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:beauty/features/legal/data/legal_documents_repository.dart';
import 'package:beauty/features/legal/domain/legal_document.dart';
import 'package:beauty/features/portfolio_manage/data/portfolio_manage_repository.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ModelOnboardingResult {
  const ModelOnboardingResult({
    required this.entityId,
    required this.eligibilityState,
  });

  final String entityId;
  final String eligibilityState;
}

abstract interface class ModelOnboardingRepository {
  Future<String?> fetchActiveCollabTermsDocumentId({String locale = 'ar'});

  Future<Result<String, CommandError>> uploadProfilePhoto({
    required Uint8List sourceBytes,
    required int width,
    required int height,
    required String intentId,
  });

  Future<Result<ModelOnboardingResult, CommandError>> registerModel({
    required String displayName,
    required String dateOfBirthIso,
    required String termsDocumentId,
    required String profilePhotoMediaId,
    required String intentId,
  });
}

final modelOnboardingRepositoryProvider = Provider<ModelOnboardingRepository>(
  (ref) =>
      SupabaseModelOnboardingRepository(ref.watch(supabaseClientProvider), ref),
);

final class SupabaseModelOnboardingRepository
    implements ModelOnboardingRepository {
  SupabaseModelOnboardingRepository(this._client, this._ref);

  final SupabaseClient _client;
  final Ref _ref;

  @override
  Future<String?> fetchActiveCollabTermsDocumentId({
    String locale = 'ar',
  }) async {
    final doc = await _ref
        .read(legalDocumentsRepositoryProvider)
        .fetchLatestDocument(LegalDocType.collaborationTerms, locale: locale);
    return doc?.id;
  }

  @override
  Future<Result<String, CommandError>> uploadProfilePhoto({
    required Uint8List sourceBytes,
    required int width,
    required int height,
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
    return Result.success(mediaId);
  }

  @override
  Future<Result<ModelOnboardingResult, CommandError>> registerModel({
    required String displayName,
    required String dateOfBirthIso,
    required String termsDocumentId,
    required String profilePhotoMediaId,
    required String intentId,
  }) async {
    final res = await _ref.read(commandClientProvider).send('model.register', {
      'display_name': displayName.trim(),
      'date_of_birth': dateOfBirthIso,
      'adult_declared': true,
      'terms_document_id': termsDocumentId,
      'profile_photo_media_id': profilePhotoMediaId,
    }, intentId: intentId);
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(
      ModelOnboardingResult(
        entityId: res.value!.entityId,
        eligibilityState: res.value!.state,
      ),
    );
  }
}
