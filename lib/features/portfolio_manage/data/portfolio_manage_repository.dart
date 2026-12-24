import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/media/image_compressor.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:beauty/features/portfolio_manage/domain/portfolio_manage_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

abstract interface class MediaUploader {
  Future<void> putBytes({
    required String url,
    required Uint8List bytes,
    required String mimeType,
  });
}

final class HttpClientMediaUploader implements MediaUploader {
  const HttpClientMediaUploader();

  @override
  Future<void> putBytes({
    required String url,
    required Uint8List bytes,
    required String mimeType,
  }) async {
    final client = HttpClient();
    try {
      final request = await client.putUrl(Uri.parse(url));
      request.headers.set(HttpHeaders.contentTypeHeader, mimeType);
      request.contentLength = bytes.length;
      request.add(bytes);
      final response = await request.close();
      await response.drain<void>();
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw HttpException('Media upload failed (${response.statusCode})');
      }
    } finally {
      client.close(force: true);
    }
  }
}

abstract interface class PortfolioManageRepository {
  Future<PortfolioManageOverview> fetchOverview(String brandId);

  Future<Result<({String entityId, MediaUploadUrls urls}), CommandError>>
  requestUpload({
    required String brandId,
    required String mimeType,
    required int byteLength,
    required String intentId,
  });

  Future<Result<String, CommandError>> finalizeMedia({
    required String mediaAssetId,
    required String intentId,
  });

  Future<Result<({String entityId, int version}), CommandError>> upsertItem({
    required String brandId,
    String? itemId,
    int? expectedVersion,
    required String mediaAssetId,
    String? title,
    String? caption,
    String? categoryId,
    required int sort,
    required String intentId,
  });

  Future<Result<int, CommandError>> setServiceLinks({
    required String itemId,
    required int expectedVersion,
    required List<String> branchServiceIds,
    required String intentId,
  });

  Future<Result<int, CommandError>> publishItem({
    required String itemId,
    required int expectedVersion,
    required String legalDocumentId,
    required String intentId,
  });

  Future<Result<int, CommandError>> hideItem({
    required String itemId,
    required int expectedVersion,
    required String intentId,
  });
}

final imageCompressorProvider = Provider<ImageCompressor>(
  (ref) => const FlutterImageCompressor(),
);

final mediaUploaderProvider = Provider<MediaUploader>(
  (ref) => const HttpClientMediaUploader(),
);

final portfolioManageRepositoryProvider = Provider<PortfolioManageRepository>(
  (ref) =>
      SupabasePortfolioManageRepository(ref, ref.watch(supabaseClientProvider)),
);

MediaUploadUrls parseUploadUrls(String? nextAction) {
  if (nextAction == null || nextAction.trim().isEmpty) {
    throw const FormatException('Missing upload URLs.');
  }
  final decoded = jsonDecode(nextAction) as Map<String, dynamic>;
  final full = decoded['full'] as String?;
  final thumb = decoded['thumb'] as String?;
  if (full == null || full.isEmpty || thumb == null || thumb.isEmpty) {
    throw const FormatException('Incomplete upload URLs.');
  }
  return MediaUploadUrls(fullUrl: full, thumbUrl: thumb);
}

class SupabasePortfolioManageRepository implements PortfolioManageRepository {
  SupabasePortfolioManageRepository(this._ref, this._client);

  final Ref _ref;
  final SupabaseClient _client;

  @override
  Future<PortfolioManageOverview> fetchOverview(String brandId) async {
    final uid = _client.auth.currentUser?.id;
    final membershipRows = await _client
        .from('brand_memberships')
        .select('id,user_id,member_role,status')
        .eq('brand_id', brandId)
        .eq('status', 'ACTIVE');

    final myMembership = membershipRows
        .where((r) => r['user_id'] == uid)
        .firstOrNull;
    var canManageMedia = myMembership?['member_role'] == 'OWNER';
    if (!canManageMedia && myMembership != null) {
      final perms = await _client
          .from('branch_permissions')
          .select('permission')
          .eq('membership_id', myMembership['id'] as String)
          .eq('permission', 'MEDIA_MANAGE');
      canManageMedia = perms.isNotEmpty;
    }
    if (!canManageMedia) {
      return PortfolioManageOverview(
        brandId: brandId,
        canManageMedia: false,
        items: const [],
        branchServices: const [],
        categories: const [],
        quota: const PortfolioQuotaInfo(used: 0, max: 0),
      );
    }

    final itemRows = await _client
        .from('portfolio_items')
        .select(
          'id,brand_id,media_asset_id,title,caption,category_id,publish_status,public_path,sort,version',
        )
        .eq('brand_id', brandId)
        .order('sort');
    final itemIds = itemRows
        .map((r) => r['id'] as String)
        .toList(growable: false);
    final linkRows = itemIds.isEmpty
        ? <dynamic>[]
        : await _client
              .from('portfolio_service_links')
              .select('portfolio_item_id,branch_service_id')
              .inFilter('portfolio_item_id', itemIds);
    final linksByItem = <String, List<String>>{};
    for (final raw in linkRows) {
      final row = raw as Map<String, dynamic>;
      final pid = row['portfolio_item_id'] as String;
      final bsid = row['branch_service_id'] as String;
      linksByItem.putIfAbsent(pid, () => <String>[]).add(bsid);
    }

    final branchRows = await _client
        .from('branches')
        .select('id,name')
        .eq('brand_id', brandId);
    final branchNames = <String, String>{
      for (final row in branchRows)
        row['id'] as String: row['name'] as String? ?? '',
    };
    final serviceRows = await _client
        .from('services')
        .select('id,name')
        .eq('brand_id', brandId);
    final serviceNames = <String, String>{
      for (final row in serviceRows)
        row['id'] as String: row['name'] as String? ?? '',
    };
    final bsRows = await _client
        .from('branch_services')
        .select('id,branch_id,service_id,price_amount,duration_min,is_active')
        .eq('brand_id', brandId);
    final branchServices = bsRows
        .map(
          (r) => PortfolioBranchServiceOption(
            id: r['id'] as String,
            branchId: r['branch_id'] as String,
            branchName: branchNames[r['branch_id']] ?? '',
            serviceName: serviceNames[r['service_id']] ?? '',
            priceAmount: (r['price_amount'] as num?) ?? 0,
            durationMin: (r['duration_min'] as num?)?.toInt() ?? 0,
            isActive: r['is_active'] == true,
          ),
        )
        .toList();

    final catRows = await _client
        .from('v_public_categories')
        .select('id,name_ar')
        .eq('is_active', true)
        .order('sort');
    final categories = catRows
        .map(
          (r) => PortfolioCategoryOption(
            id: r['id'] as String,
            nameAr: r['name_ar'] as String? ?? '',
          ),
        )
        .toList();

    final entRows = await _client
        .from('v_my_brand_entitlement')
        .select('limits,usage')
        .eq('brand_id', brandId)
        .limit(1);
    var used = 0;
    var max = 0;
    if (entRows.isNotEmpty) {
      final ent = entRows.first;
      final limits = ent['limits'] as Map<String, dynamic>? ?? const {};
      final usage = ent['usage'] as Map<String, dynamic>? ?? const {};
      used = (usage['portfolio_published'] as num?)?.toInt() ?? 0;
      max = (limits['portfolio_published_max'] as num?)?.toInt() ?? 0;
    }

    final docRows = await _client
        .from('v_public_legal_documents')
        .select('id,doc_type,version,body_md')
        .eq('doc_type', 'RIGHTS_DECLARATION')
        .eq('status', 'PUBLISHED')
        .order('published_at', ascending: false)
        .limit(1);
    final doc = docRows.firstOrNull;

    final items = itemRows
        .map(
          (r) => PortfolioItemModel(
            id: r['id'] as String,
            brandId: r['brand_id'] as String,
            mediaAssetId: r['media_asset_id'] as String,
            title: r['title'] as String?,
            caption: r['caption'] as String?,
            categoryId: r['category_id'] as String?,
            publishStatus: r['publish_status'] as String? ?? 'DRAFT',
            publicPath: r['public_path'] as String?,
            sort: (r['sort'] as num?)?.toInt() ?? 0,
            version: (r['version'] as num?)?.toInt() ?? 1,
            linkedBranchServiceIds:
                linksByItem[r['id'] as String] ?? const <String>[],
          ),
        )
        .toList();

    return PortfolioManageOverview(
      brandId: brandId,
      canManageMedia: true,
      items: items,
      branchServices: branchServices,
      categories: categories,
      quota: PortfolioQuotaInfo(used: used, max: max),
      rightsDocumentId: doc?['id'] as String?,
      rightsDocumentTitle: doc == null
          ? null
          : 'RIGHTS_DECLARATION v${doc['version']}',
      rightsDocumentBody: doc?['body_md'] as String?,
    );
  }

  @override
  Future<Result<({String entityId, MediaUploadUrls urls}), CommandError>>
  requestUpload({
    required String brandId,
    required String mimeType,
    required int byteLength,
    required String intentId,
  }) async {
    final res = await _ref.read(commandClientProvider).send(
      'media.requestUpload',
      {
        'owner_type': 'BRAND',
        'owner_id': brandId,
        'mime': mimeType,
        'bytes': byteLength,
      },
      intentId: intentId,
    );
    if (!res.isSuccess) return Result.failure(res.error!);
    try {
      final urls = parseUploadUrls(res.value!.nextAction);
      return Result.success((entityId: res.value!.entityId, urls: urls));
    } catch (_) {
      return const Result.failure(
        CommandError(
          code: 'VALIDATION_ERROR',
          messageKey: 'UPLOAD_URLS_INVALID',
          retryable: true,
        ),
      );
    }
  }

  @override
  Future<Result<String, CommandError>> finalizeMedia({
    required String mediaAssetId,
    required String intentId,
  }) async {
    final res = await _ref
        .read(commandClientProvider)
        .send(
          'media.finalize',
          const <String, dynamic>{},
          aggregateId: mediaAssetId,
          intentId: intentId,
        );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.entityId);
  }

  @override
  Future<Result<({String entityId, int version}), CommandError>> upsertItem({
    required String brandId,
    String? itemId,
    int? expectedVersion,
    required String mediaAssetId,
    String? title,
    String? caption,
    String? categoryId,
    required int sort,
    required String intentId,
  }) async {
    final res = await _ref
        .read(commandClientProvider)
        .send(
          'portfolio.upsertItem',
          {
            'brand_id': brandId,
            'media_asset_id': mediaAssetId,
            'title': title,
            'caption': caption,
            'category_id': categoryId,
            'sort': sort,
          },
          aggregateId: itemId,
          expectedVersion: expectedVersion,
          intentId: intentId,
        );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success((
      entityId: res.value!.entityId,
      version: res.value!.version,
    ));
  }

  @override
  Future<Result<int, CommandError>> setServiceLinks({
    required String itemId,
    required int expectedVersion,
    required List<String> branchServiceIds,
    required String intentId,
  }) async {
    final res = await _ref
        .read(commandClientProvider)
        .send(
          'portfolio.setServiceLinks',
          {'branch_service_ids': branchServiceIds},
          aggregateId: itemId,
          expectedVersion: expectedVersion,
          intentId: intentId,
        );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.version);
  }

  @override
  Future<Result<int, CommandError>> publishItem({
    required String itemId,
    required int expectedVersion,
    required String legalDocumentId,
    required String intentId,
  }) async {
    final res = await _ref
        .read(commandClientProvider)
        .send(
          'portfolio.publish',
          {
            'source': 'SELF_DECLARATION',
            'legal_document_id': legalDocumentId,
            'all_subjects_consented': true,
            'photographer_rights_declared': true,
          },
          aggregateId: itemId,
          expectedVersion: expectedVersion,
          intentId: intentId,
        );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.version);
  }

  @override
  Future<Result<int, CommandError>> hideItem({
    required String itemId,
    required int expectedVersion,
    required String intentId,
  }) async {
    final res = await _ref
        .read(commandClientProvider)
        .send(
          'portfolio.hide',
          const <String, dynamic>{},
          aggregateId: itemId,
          expectedVersion: expectedVersion,
          intentId: intentId,
        );
    if (!res.isSuccess) return Result.failure(res.error!);
    return Result.success(res.value!.version);
  }
}
