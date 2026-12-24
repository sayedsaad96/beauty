import 'package:beauty/core/flags/feature_flags.dart';
import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/app_toast.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/form_fields.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/portfolio_manage/data/portfolio_manage_repository.dart';
import 'package:beauty/features/portfolio_manage/domain/portfolio_manage_models.dart';
import 'package:beauty/features/portfolio_view/widgets/look_preview_card.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

typedef PortfolioImagePicker = Future<PendingPortfolioUpload?> Function();

final portfolioImagePickerProvider = Provider<PortfolioImagePicker>((ref) {
  final picker = ImagePicker();
  const uuid = Uuid();
  return () async {
    final file = await picker.pickImage(source: ImageSource.gallery);
    if (file == null) return null;
    final bytes = await file.readAsBytes();
    final decoded = await decodeImageFromList(bytes);
    final mime = file.mimeType == 'image/jpeg' ? 'image/jpeg' : 'image/webp';
    return PendingPortfolioUpload(
      intentId: uuid.v4(),
      sourceBytes: bytes,
      sourceWidth: decoded.width,
      sourceHeight: decoded.height,
      mimeType: mime,
    );
  };
});

class PortfolioManageScreen extends ConsumerStatefulWidget {
  const PortfolioManageScreen({required this.brandId, this.onBack, super.key});

  final String brandId;
  final VoidCallback? onBack;

  @override
  ConsumerState<PortfolioManageScreen> createState() =>
      _PortfolioManageScreenState();
}

class _PortfolioManageScreenState extends ConsumerState<PortfolioManageScreen> {
  final _uuid = const Uuid();
  AsyncViewStatus _status = AsyncViewStatus.loading;
  PortfolioManageOverview? _overview;
  String _filter = 'ALL';
  MediaUploadState _uploadState = MediaUploadState.idle;
  PendingPortfolioUpload? _pendingUpload;
  String? _uploadError;
  String? _actionError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _status = AsyncViewStatus.loading;
      _actionError = null;
    });
    try {
      final data = await ref
          .read(portfolioManageRepositoryProvider)
          .fetchOverview(widget.brandId);
      if (!mounted) return;
      if (!data.canManageMedia) {
        setState(() {
          _overview = data;
          _status = AsyncViewStatus.forbidden;
        });
        return;
      }
      setState(() {
        _overview = data;
        _status = AsyncViewStatus.data;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _status = AsyncViewStatus.error);
    }
  }

  Future<void> _pickAndUpload() async {
    final pending = await ref.read(portfolioImagePickerProvider)();
    if (pending == null || !mounted) return;
    await _runUpload(pending);
  }

  Future<void> _runUpload(PendingPortfolioUpload pending) async {
    final repo = ref.read(portfolioManageRepositoryProvider);
    final compressor = ref.read(imageCompressorProvider);
    final uploader = ref.read(mediaUploaderProvider);
    final l10n = AppLocalizations.of(context)!;

    setState(() {
      _pendingUpload = pending;
      _uploadError = null;
      _uploadState = MediaUploadState.compressing;
    });

    try {
      final compressed = await compressor.compress(
        sourceBytes: pending.sourceBytes,
        sourceWidth: pending.sourceWidth,
        sourceHeight: pending.sourceHeight,
        mimeType: pending.mimeType,
      );
      if (!mounted) return;
      setState(() => _uploadState = MediaUploadState.uploading);

      final req = await repo.requestUpload(
        brandId: widget.brandId,
        mimeType: compressed.mimeType,
        byteLength: compressed.fullBytes.length,
        intentId: '${pending.intentId}-request',
      );
      if (!req.isSuccess) {
        if (!mounted) return;
        setState(() {
          _uploadState = MediaUploadState.failed;
          _uploadError = req.error!.code;
        });
        return;
      }

      final uploadData = req.value!;
      await uploader.putBytes(
        url: uploadData.urls.fullUrl,
        bytes: compressed.fullBytes,
        mimeType: compressed.mimeType,
      );
      await uploader.putBytes(
        url: uploadData.urls.thumbUrl,
        bytes: compressed.thumbnailBytes,
        mimeType: compressed.mimeType,
      );
      if (!mounted) return;
      setState(() => _uploadState = MediaUploadState.finalizing);

      final fin = await repo.finalizeMedia(
        mediaAssetId: uploadData.entityId,
        intentId: '${pending.intentId}-finalize',
      );
      if (!fin.isSuccess) {
        if (!mounted) return;
        setState(() {
          _uploadState = MediaUploadState.failed;
          _uploadError = fin.error!.code;
        });
        return;
      }

      final upsert = await repo.upsertItem(
        brandId: widget.brandId,
        mediaAssetId: uploadData.entityId,
        title: pending.title,
        caption: pending.caption,
        categoryId: pending.categoryId,
        sort: (_overview?.items.length ?? 0),
        intentId: '${pending.intentId}-item',
      );
      if (!upsert.isSuccess) {
        if (!mounted) return;
        setState(() {
          _uploadState = MediaUploadState.failed;
          _uploadError = upsert.error!.code;
        });
        return;
      }

      if (!mounted) return;
      setState(() {
        _uploadState = MediaUploadState.done;
        _pendingUpload = null;
      });
      AppToast.show(
        context,
        l10n.portfolioUploadSuccess,
        tone: AppToastTone.success,
      );
      await _load();
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _uploadState = MediaUploadState.failed;
        _uploadError = l10n.portfolioUploadFailed;
      });
    }
  }

  Future<void> _openEditor(
    PortfolioItemModel item,
    PortfolioManageOverview overview,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final draft = await showDialog<_PortfolioEditDraft>(
      context: context,
      builder: (_) => _PortfolioEditorDialog(item: item, overview: overview),
    );
    if (draft == null || !mounted) return;
    final repo = ref.read(portfolioManageRepositoryProvider);
    final saved = await repo.upsertItem(
      brandId: widget.brandId,
      itemId: item.id,
      expectedVersion: item.version,
      mediaAssetId: item.mediaAssetId,
      title: draft.title,
      caption: draft.caption,
      categoryId: draft.categoryId,
      sort: item.sort,
      intentId: _uuid.v4(),
    );
    if (!mounted) return;
    if (!saved.isSuccess) {
      setState(() => _actionError = saved.error!.code);
      return;
    }
    final linked = await repo.setServiceLinks(
      itemId: item.id,
      expectedVersion: saved.value!.version,
      branchServiceIds: draft.linkedBranchServiceIds,
      intentId: _uuid.v4(),
    );
    if (!mounted) return;
    if (!linked.isSuccess) {
      setState(() => _actionError = linked.error!.code);
      return;
    }
    AppToast.show(
      context,
      l10n.portfolioSavedToast,
      tone: AppToastTone.success,
    );
    await _load();
  }

  Future<void> _openPublishDialog(
    PortfolioItemModel item,
    PortfolioManageOverview overview,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final docId = overview.rightsDocumentId;
    if (docId == null || docId.isEmpty) {
      setState(() => _actionError = l10n.portfolioRightsDocMissing);
      return;
    }
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (_) => _PublishRightsDialog(
        title: overview.rightsDocumentTitle ?? l10n.portfolioRightsTitle,
        body: overview.rightsDocumentBody ?? l10n.portfolioRightsFallbackBody,
      ),
    );
    if (confirmed != true || !mounted) return;
    final res = await ref
        .read(portfolioManageRepositoryProvider)
        .publishItem(
          itemId: item.id,
          expectedVersion: item.version,
          legalDocumentId: docId,
          intentId: _uuid.v4(),
        );
    if (!mounted) return;
    if (!res.isSuccess) {
      setState(() => _actionError = res.error!.code);
      return;
    }
    AppToast.show(
      context,
      l10n.portfolioPublishedToast,
      tone: AppToastTone.success,
    );
    await _load();
  }

  Future<void> _hideItem(PortfolioItemModel item) async {
    final l10n = AppLocalizations.of(context)!;
    final res = await ref
        .read(portfolioManageRepositoryProvider)
        .hideItem(
          itemId: item.id,
          expectedVersion: item.version,
          intentId: _uuid.v4(),
        );
    if (!mounted) return;
    if (!res.isSuccess) {
      setState(() => _actionError = res.error!.code);
      return;
    }
    AppToast.show(context, l10n.portfolioHiddenToast);
    await _load();
  }

  void _openClientPreview(
    PortfolioItemModel item,
    PortfolioManageOverview overview,
  ) {
    final categoryName = overview.categories
        .where((c) => c.id == item.categoryId)
        .map((c) => c.nameAr)
        .firstOrNull;
    final linkedServices = overview.branchServices
        .where((s) => item.linkedBranchServiceIds.contains(s.id))
        .toList();
    final activeLinked = linkedServices.where((s) => s.isActive).firstOrNull;
    final l10n = AppLocalizations.of(context)!;
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(BeautySpacing.gutter),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.portfolioPreviewAsClient,
                style: Theme.of(sheetContext).textTheme.titleMedium,
              ),
              const SizedBox(height: BeautySpacing.space12),
              LookPreviewCard(
                title: item.title ?? l10n.portfolioUntitled,
                caption: item.caption,
                categoryName: categoryName,
                isLinked: linkedServices.isNotEmpty,
                bookableNow: activeLinked != null,
                priceAmount: activeLinked?.priceAmount,
                durationMinutes: activeLinked?.durationMin,
                onBook: () => Navigator.of(sheetContext).pop(),
                onViewServices: () => Navigator.of(sheetContext).pop(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  String _statusLabel(AppLocalizations l10n, String status) => switch (status) {
    'DRAFT' => l10n.portfolioFilterDraft,
    'PUBLISHED' => l10n.portfolioFilterPublished,
    'HIDDEN' => l10n.portfolioFilterHidden,
    _ => status,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = BeautyTokens.of(context);
    final videoEnabled = ref
        .watch(featureFlagsProvider)
        .value
        .isEnabled('PORTFOLIO_VIDEO');

    return Scaffold(
      appBar: AppTopBar(
        title: l10n.portfolioManageTitle,
        backLabel: widget.onBack == null ? null : l10n.designBack,
        onBack: widget.onBack,
      ),
      body: SafeArea(
        top: false,
        child: AsyncStateView<PortfolioManageOverview>(
          status: _status,
          data: _overview,
          onRetry: _load,
          dataBuilder: (context, overview) {
            final filtered = _filter == 'ALL'
                ? overview.items
                : overview.items
                      .where((i) => i.publishStatus == _filter)
                      .toList();
            final isUploading =
                _uploadState == MediaUploadState.compressing ||
                _uploadState == MediaUploadState.uploading ||
                _uploadState == MediaUploadState.finalizing;

            return ListView(
              padding: const EdgeInsets.all(BeautySpacing.gutter),
              children: [
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        l10n.portfolioQuotaLabel(
                          overview.quota.used,
                          overview.quota.max,
                        ),
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: BeautySpacing.space8),
                      LinearProgressIndicator(
                        value: overview.quota.ratio,
                        color: overview.quota.isOverLimit
                            ? colors.danger
                            : colors.primary,
                      ),
                      if (overview.quota.isOverLimit) ...[
                        const SizedBox(height: BeautySpacing.space8),
                        Text(
                          l10n.portfolioQuotaExceeded,
                          style: TextStyle(color: colors.danger),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: BeautySpacing.space12),
                if (_actionError != null) ...[
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.dangerContainer,
                      borderRadius: BeautyRadii.md,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(BeautySpacing.space12),
                      child: Text(
                        _actionError!,
                        style: TextStyle(color: colors.danger),
                      ),
                    ),
                  ),
                  const SizedBox(height: BeautySpacing.space12),
                ],
                AppButton(
                  label: l10n.portfolioUploadImageCta,
                  loading: isUploading,
                  onPressed: _pickAndUpload,
                ),
                if (videoEnabled) ...[
                  const SizedBox(height: BeautySpacing.space8),
                  AppButton(
                    label: l10n.portfolioUploadVideoCta,
                    variant: AppButtonVariant.outline,
                    onPressed: null,
                  ),
                ],
                if (_uploadState == MediaUploadState.failed &&
                    _pendingUpload != null) ...[
                  const SizedBox(height: BeautySpacing.space12),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.dangerContainer,
                      borderRadius: BeautyRadii.md,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(BeautySpacing.space12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            _uploadError ?? l10n.portfolioUploadFailed,
                            style: TextStyle(color: colors.danger),
                          ),
                          const SizedBox(height: BeautySpacing.space8),
                          AppButton(
                            label: l10n.portfolioRetryUploadCta,
                            variant: AppButtonVariant.outline,
                            onPressed: () => _runUpload(_pendingUpload!),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: BeautySpacing.space12),
                Wrap(
                  spacing: BeautySpacing.space8,
                  children: [
                    for (final entry in [
                      ('ALL', l10n.portfolioFilterAll),
                      ('DRAFT', l10n.portfolioFilterDraft),
                      ('PUBLISHED', l10n.portfolioFilterPublished),
                      ('HIDDEN', l10n.portfolioFilterHidden),
                    ])
                      ChoiceChip(
                        label: Text(entry.$2),
                        selected: _filter == entry.$1,
                        onSelected: (_) => setState(() => _filter = entry.$1),
                      ),
                  ],
                ),
                const SizedBox(height: BeautySpacing.space16),
                if (filtered.isEmpty)
                  Text(l10n.portfolioEmptyState)
                else
                  for (final item in filtered) ...[
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Text(
                                  item.title ?? l10n.portfolioUntitled,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium,
                                ),
                              ),
                              DecoratedBox(
                                decoration: BoxDecoration(
                                  color: item.isPublished
                                      ? colors.successContainer
                                      : colors.surfaceMuted,
                                  borderRadius: BeautyRadii.pill,
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: BeautySpacing.space8,
                                    vertical: BeautySpacing.space4,
                                  ),
                                  child: Text(
                                    _statusLabel(l10n, item.publishStatus),
                                    style: Theme.of(context)
                                        .textTheme
                                        .labelSmall,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (item.caption != null &&
                              item.caption!.trim().isNotEmpty) ...[
                            const SizedBox(height: BeautySpacing.space4),
                            Text(
                              item.caption!,
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                          ],
                          const SizedBox(height: BeautySpacing.space12),
                          Wrap(
                            spacing: BeautySpacing.space8,
                            runSpacing: BeautySpacing.space8,
                            children: [
                              AppButton(
                                label: l10n.portfolioEditCta,
                                size: AppButtonSize.sm,
                                variant: AppButtonVariant.outline,
                                onPressed: () => _openEditor(item, overview),
                              ),
                              AppButton(
                                label: l10n.portfolioPreviewAsClient,
                                size: AppButtonSize.sm,
                                variant: AppButtonVariant.outline,
                                onPressed: () =>
                                    _openClientPreview(item, overview),
                              ),
                              if (!item.isPublished)
                                AppButton(
                                  label: l10n.portfolioPublishCta,
                                  size: AppButtonSize.sm,
                                  onPressed: () =>
                                      _openPublishDialog(item, overview),
                                )
                              else
                                AppButton(
                                  label: l10n.portfolioHideCta,
                                  size: AppButtonSize.sm,
                                  variant: AppButtonVariant.ghost,
                                  onPressed: () => _hideItem(item),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: BeautySpacing.space12),
                  ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _PortfolioEditDraft {
  const _PortfolioEditDraft({
    this.title,
    this.caption,
    this.categoryId,
    required this.linkedBranchServiceIds,
  });

  final String? title;
  final String? caption;
  final String? categoryId;
  final List<String> linkedBranchServiceIds;
}

class _PortfolioEditorDialog extends StatefulWidget {
  const _PortfolioEditorDialog({required this.item, required this.overview});

  final PortfolioItemModel item;
  final PortfolioManageOverview overview;

  @override
  State<_PortfolioEditorDialog> createState() => _PortfolioEditorDialogState();
}

class _PortfolioEditorDialogState extends State<_PortfolioEditorDialog> {
  late final TextEditingController _titleCtrl;
  late final TextEditingController _captionCtrl;
  String? _categoryId;
  late Set<String> _linkedServiceIds;

  @override
  void initState() {
    super.initState();
    _titleCtrl = TextEditingController(text: widget.item.title ?? '');
    _captionCtrl = TextEditingController(text: widget.item.caption ?? '');
    _categoryId = widget.item.categoryId;
    _linkedServiceIds = Set<String>.from(widget.item.linkedBranchServiceIds);
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _captionCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(l10n.portfolioEditCta),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppTextField(
                label: l10n.portfolioItemTitleLabel,
                controller: _titleCtrl,
              ),
              const SizedBox(height: BeautySpacing.space12),
              AppTextField(
                label: l10n.portfolioItemCaptionLabel,
                controller: _captionCtrl,
                maxLines: 3,
              ),
              if (widget.overview.categories.isNotEmpty) ...[
                const SizedBox(height: BeautySpacing.space12),
                DropdownButtonFormField<String?>(
                  initialValue: _categoryId,
                  decoration: InputDecoration(
                    labelText: l10n.brandOnboardingCategoryLabel,
                  ),
                  items: [
                    DropdownMenuItem<String?>(
                      value: null,
                      child: Text(l10n.portfolioNoCategory),
                    ),
                    for (final cat in widget.overview.categories)
                      DropdownMenuItem<String?>(
                        value: cat.id,
                        child: Text(cat.nameAr),
                      ),
                  ],
                  onChanged: (v) => setState(() => _categoryId = v),
                ),
              ],
              if (widget.overview.branchServices.isNotEmpty) ...[
                const SizedBox(height: BeautySpacing.space12),
                Text(
                  l10n.portfolioLinkServicesLabel,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                for (final svc in widget.overview.branchServices)
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: _linkedServiceIds.contains(svc.id),
                    title: Text('${svc.serviceName} (${svc.branchName})'),
                    onChanged: (checked) {
                      setState(() {
                        if (checked == true) {
                          _linkedServiceIds.add(svc.id);
                        } else {
                          _linkedServiceIds.remove(svc.id);
                        }
                      });
                    },
                  ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.designCancel),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(
            _PortfolioEditDraft(
              title: _titleCtrl.text.trim().isEmpty
                  ? null
                  : _titleCtrl.text.trim(),
              caption: _captionCtrl.text.trim().isEmpty
                  ? null
                  : _captionCtrl.text.trim(),
              categoryId: _categoryId,
              linkedBranchServiceIds: _linkedServiceIds.toList(),
            ),
          ),
          child: Text(l10n.designSave),
        ),
      ],
    );
  }
}

class _PublishRightsDialog extends StatefulWidget {
  const _PublishRightsDialog({required this.title, required this.body});

  final String title;
  final String body;

  @override
  State<_PublishRightsDialog> createState() => _PublishRightsDialogState();
}

class _PublishRightsDialogState extends State<_PublishRightsDialog> {
  bool _subjectsConsented = false;
  bool _photographerDeclared = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final canSubmit = _subjectsConsented && _photographerDeclared;
    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.body),
            const SizedBox(height: BeautySpacing.space12),
            CheckboxListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              value: _subjectsConsented,
              title: Text(l10n.portfolioRightsSubjectsConsent),
              onChanged: (v) => setState(() => _subjectsConsented = v == true),
            ),
            CheckboxListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              value: _photographerDeclared,
              title: Text(l10n.portfolioRightsPhotographerConsent),
              onChanged: (v) =>
                  setState(() => _photographerDeclared = v == true),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: Text(l10n.designCancel),
        ),
        TextButton(
          onPressed: canSubmit ? () => Navigator.of(context).pop(true) : null,
          child: Text(l10n.portfolioPublishCta),
        ),
      ],
    );
  }
}
