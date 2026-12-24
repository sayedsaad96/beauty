import 'dart:typed_data';

import 'package:beauty/app/app.dart';
import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/flags/feature_flags.dart';
import 'package:beauty/core/media/image_compressor.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/theme/app_theme.dart';
import 'package:beauty/features/portfolio_manage/data/portfolio_manage_repository.dart';
import 'package:beauty/features/portfolio_manage/domain/portfolio_manage_models.dart';
import 'package:beauty/features/portfolio_manage/presentation/portfolio_manage_screen.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FakeCompressor implements ImageCompressor {
  int calls = 0;

  @override
  Future<CompressedImageResult> compress({
    required Uint8List sourceBytes,
    required int sourceWidth,
    required int sourceHeight,
    String mimeType = 'image/webp',
    int fullQuality = 84,
    int thumbnailQuality = 78,
  }) async {
    calls++;
    final full = computeScaledDimensions(
      width: sourceWidth,
      height: sourceHeight,
      maxLongestEdge: ImageCompressor.maxFullEdgePx,
    );
    final thumb = computeScaledDimensions(
      width: sourceWidth,
      height: sourceHeight,
      maxLongestEdge: ImageCompressor.maxThumbnailEdgePx,
    );
    return CompressedImageResult(
      fullBytes: Uint8List.fromList([1, 2, 3, 4]),
      thumbnailBytes: Uint8List.fromList([5, 6]),
      fullDimensions: full,
      thumbnailDimensions: thumb,
      mimeType: mimeType,
      exifStripped: true,
    );
  }
}

class _FakeUploader implements MediaUploader {
  int failFirst = 0;
  int calls = 0;

  @override
  Future<void> putBytes({
    required String url,
    required Uint8List bytes,
    required String mimeType,
  }) async {
    calls++;
    if (calls <= failFirst) {
      throw Exception('temporary network error');
    }
  }
}

class _FakePortfolioRepo implements PortfolioManageRepository {
  _FakePortfolioRepo({
    this.canManageMedia = true,
    List<PortfolioItemModel>? items,
  }) : items = items ?? [];

  final bool canManageMedia;
  final List<PortfolioItemModel> items;
  final List<String> requestIntentIds = [];
  String? publishedDocId;

  @override
  Future<PortfolioManageOverview> fetchOverview(String brandId) async =>
      PortfolioManageOverview(
        brandId: brandId,
        canManageMedia: canManageMedia,
        items: items,
        branchServices: const [
          PortfolioBranchServiceOption(
            id: 'bs-1',
            branchId: 'br-1',
            branchName: 'الزمالك',
            serviceName: 'مكياج عروس',
            priceAmount: 4500,
            durationMin: 120,
            isActive: true,
          ),
        ],
        categories: const [
          PortfolioCategoryOption(id: 'cat-1', nameAr: 'عرائس'),
        ],
        quota: const PortfolioQuotaInfo(used: 12, max: 60),
        rightsDocumentId: 'doc-rights-1',
        rightsDocumentTitle: 'RIGHTS_DECLARATION v1',
        rightsDocumentBody: 'أقر بملكية الحقوق وموافقة جميع الأشخاص.',
      );

  @override
  Future<Result<({String entityId, MediaUploadUrls urls}), CommandError>>
  requestUpload({
    required String brandId,
    required String mimeType,
    required int byteLength,
    required String intentId,
  }) async {
    requestIntentIds.add(intentId);
    return const Result.success((
      entityId: 'asset-1',
      urls: MediaUploadUrls(
        fullUrl: 'https://upload.example/full',
        thumbUrl: 'https://upload.example/thumb',
      ),
    ));
  }

  @override
  Future<Result<String, CommandError>> finalizeMedia({
    required String mediaAssetId,
    required String intentId,
  }) async => Result.success(mediaAssetId);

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
  }) async => const Result.success((entityId: 'item-new', version: 1));

  @override
  Future<Result<int, CommandError>> setServiceLinks({
    required String itemId,
    required int expectedVersion,
    required List<String> branchServiceIds,
    required String intentId,
  }) async => Result.success(expectedVersion + 1);

  @override
  Future<Result<int, CommandError>> publishItem({
    required String itemId,
    required int expectedVersion,
    required String legalDocumentId,
    required String intentId,
  }) async {
    publishedDocId = legalDocumentId;
    return Result.success(expectedVersion + 1);
  }

  @override
  Future<Result<int, CommandError>> hideItem({
    required String itemId,
    required int expectedVersion,
    required String intentId,
  }) async => Result.success(expectedVersion + 1);
}

Widget _wrap({
  required _FakePortfolioRepo repo,
  _FakeCompressor? compressor,
  _FakeUploader? uploader,
  PortfolioImagePicker? picker,
  bool videoFlag = false,
}) {
  final flags = FeatureFlagsCache(
    load: () async =>
        PublicSettings(flags: {'PORTFOLIO_VIDEO': videoFlag}, config: const {}),
  );
  if (videoFlag) {
    flags.value = const PublicSettings(
      flags: {'PORTFOLIO_VIDEO': true},
      config: {},
    );
  }
  return ProviderScope(
    overrides: [
      portfolioManageRepositoryProvider.overrideWithValue(repo),
      imageCompressorProvider.overrideWithValue(
        compressor ?? _FakeCompressor(),
      ),
      mediaUploaderProvider.overrideWithValue(uploader ?? _FakeUploader()),
      if (picker != null)
        portfolioImagePickerProvider.overrideWithValue(picker),
      featureFlagsProvider.overrideWith((ref) => flags),
    ],
    child: MaterialApp(
      theme: AppTheme.light(),
      locale: const Locale('ar'),
      localizationsDelegates: appLocalizationDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: const PortfolioManageScreen(brandId: 'brand-1'),
    ),
  );
}

void main() {
  testWidgets('AT-04 restricts access when lacking MEDIA_MANAGE', (
    tester,
  ) async {
    await tester.pumpWidget(
      _wrap(repo: _FakePortfolioRepo(canManageMedia: false)),
    );
    await tester.pumpAndSettle();

    expect(find.byType(RestrictedView), findsOneWidget);
  });

  testWidgets(
    'AT-07 upload compresses image and retries failed upload with same intentId',
    (tester) async {
      final repo = _FakePortfolioRepo();
      final compressor = _FakeCompressor();
      final uploader = _FakeUploader()..failFirst = 1;
      await tester.pumpWidget(
        _wrap(
          repo: repo,
          compressor: compressor,
          uploader: uploader,
          picker: () async => PendingPortfolioUpload(
            intentId: 'fixed-intent-42',
            sourceBytes: Uint8List.fromList([9, 8, 7]),
            sourceWidth: 4000,
            sourceHeight: 3000,
            mimeType: 'image/webp',
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('12/60'), findsNothing);
      expect(find.textContaining('12'), findsOneWidget);
      expect(find.text('رفع فيديو'), findsNothing);

      await tester.tap(find.text('رفع صورة جديدة'));
      await tester.pumpAndSettle();

      expect(compressor.calls, 1);
      expect(find.text('إعادة المحاولة'), findsOneWidget);

      await tester.tap(find.text('إعادة المحاولة'));
      await tester.pumpAndSettle();

      expect(repo.requestIntentIds, [
        'fixed-intent-42-request',
        'fixed-intent-42-request',
      ]);
      expect(compressor.calls, 2);
    },
  );

  testWidgets(
    'AT-04 client preview shows عرض الخدمات for unlinked and احجزي موعدك for linked bookable',
    (tester) async {
      final repo = _FakePortfolioRepo(
        items: const [
          PortfolioItemModel(
            id: 'p-unlinked',
            brandId: 'brand-1',
            mediaAssetId: 'a-1',
            title: 'لوك غير مرتبط',
            publishStatus: 'DRAFT',
            sort: 0,
            version: 1,
          ),
          PortfolioItemModel(
            id: 'p-linked',
            brandId: 'brand-1',
            mediaAssetId: 'a-2',
            title: 'لوك مرتبط',
            publishStatus: 'PUBLISHED',
            sort: 1,
            version: 1,
            linkedBranchServiceIds: ['bs-1'],
          ),
        ],
      );
      await tester.pumpWidget(_wrap(repo: repo));
      await tester.pumpAndSettle();

      // Preview unlinked item
      await tester.tap(find.text('معاينة كعميلة').first);
      await tester.pumpAndSettle();
      expect(find.text('عرض الخدمات'), findsOneWidget);
      expect(find.textContaining('احجزي'), findsNothing);

      await tester.tap(find.text('عرض الخدمات'));
      await tester.pumpAndSettle();

      // Preview linked active item
      await tester.tap(find.text('معاينة كعميلة').at(1));
      await tester.pumpAndSettle();
      expect(find.text('احجزي موعدك'), findsOneWidget);
    },
  );

  testWidgets('AT-07 publish requires both rights checkboxes', (tester) async {
    final repo = _FakePortfolioRepo(
      items: const [
        PortfolioItemModel(
          id: 'p-1',
          brandId: 'brand-1',
          mediaAssetId: 'a-1',
          title: 'مسودة إطلالة',
          publishStatus: 'DRAFT',
          sort: 0,
          version: 2,
        ),
      ],
    );
    await tester.pumpWidget(_wrap(repo: repo));
    await tester.pumpAndSettle();

    await tester.tap(find.text('نشر الإطلالة'));
    await tester.pumpAndSettle();

    expect(find.text('RIGHTS_DECLARATION v1'), findsOneWidget);
    await tester.tap(find.text('نشر الإطلالة').last);
    await tester.pumpAndSettle();
    expect(repo.publishedDocId, isNull);

    final checkboxes = find.byType(CheckboxListTile);
    await tester.tap(checkboxes.at(0));
    await tester.tap(checkboxes.at(1));
    await tester.pumpAndSettle();

    await tester.tap(find.text('نشر الإطلالة').last);
    await tester.pumpAndSettle();
    expect(repo.publishedDocId, 'doc-rights-1');
  });
}
