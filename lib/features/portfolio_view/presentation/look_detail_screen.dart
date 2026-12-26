import 'package:beauty/core/analytics/impression_tracker.dart';
import 'package:beauty/core/links/attribution_token_store.dart';
import 'package:beauty/core/links/link_resolver.dart';
import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/portfolio_view/data/look_detail_repository.dart';
import 'package:beauty/features/portfolio_view/domain/look_detail_models.dart';
import 'package:beauty/features/portfolio_view/widgets/look_preview_card.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:uuid/uuid.dart';

/// Compile-time toggle enabling safety reporting once M8-05 lands.
const bool kSafetyReportEnabled = true;

class LookDetailScreen extends ConsumerStatefulWidget {
  const LookDetailScreen({
    required this.lookId,
    this.linkDomain = 'beauty.example',
    this.fromShareLink = false,
    this.attributionToken,
    this.onBack,
    this.onOpenBrand,
    this.onBookLook,
    this.onOpenOtherLook,
    this.onReportLook,
    super.key,
  });

  final String lookId;
  final String linkDomain;
  final bool fromShareLink;
  final String? attributionToken;
  final VoidCallback? onBack;
  final ValueChanged<String>? onOpenBrand;
  final void Function(String brandId, String branchId, String serviceId)?
  onBookLook;
  final ValueChanged<String>? onOpenOtherLook;
  final ValueChanged<String>? onReportLook;

  @override
  ConsumerState<LookDetailScreen> createState() => _LookDetailScreenState();
}

class _LookDetailScreenState extends ConsumerState<LookDetailScreen> {
  final _uuid = const Uuid();
  AsyncViewStatus _status = AsyncViewStatus.loading;
  LookDetailData? _data;
  String? _selectedBranchId;
  bool _saved = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _status = AsyncViewStatus.loading);
    try {
      final repo = ref.read(lookDetailRepositoryProvider);
      final data = await repo.fetchLook(widget.lookId);
      if (!mounted) return;
      if (data == null) {
        setState(() {
          _data = null;
          _status = AsyncViewStatus.notFound;
        });
        return;
      }
      final active = data.activeLinkedServices;
      setState(() {
        _data = data;
        _saved = data.isSaved;
        _selectedBranchId = active.isNotEmpty ? active.first.branchId : null;
        _status = AsyncViewStatus.data;
      });
      final store = ref.read(attributionTokenStoreProvider);
      final incomingToken = widget.attributionToken;
      if (incomingToken != null && incomingToken.isNotEmpty) {
        await store.save(
          brandId: data.brandId,
          token: incomingToken,
          sourceKind: widget.fromShareLink ? 'SHARE_LINK' : 'DISCOVERY',
        );
      } else if (!widget.fromShareLink &&
          !(await store.hasShareAttributionForBrand(data.brandId))) {
        final token = await repo.recordDiscoveryTouch(
          data.brandId,
          intentId: _uuid.v4(),
        );
        if (token != null && token.isNotEmpty) {
          await store.save(
            brandId: data.brandId,
            token: token,
            sourceKind: 'DISCOVERY',
          );
        }
      }
      ref
          .read(impressionTrackerProvider)
          .record(ImpressionEventName.lookViewed, data.id);
    } catch (_) {
      if (!mounted) return;
      setState(() => _status = AsyncViewStatus.error);
    }
  }

  Future<void> _toggleSave() async {
    final prev = _saved;
    setState(() => _saved = !prev);
    final res = await ref
        .read(lookDetailRepositoryProvider)
        .setSaved(lookId: widget.lookId, saved: !prev, intentId: _uuid.v4());
    if (!mounted) return;
    if (!res.isSuccess) setState(() => _saved = prev);
  }

  Future<void> _shareLook(LookDetailData data) async {
    final url = buildShareUrl(
      linkDomain: widget.linkDomain,
      sharePath: data.sharePath,
      defaultPrefix: '/l/',
    );
    if (url == null) return;
    await SharePlus.instance.share(ShareParams(text: url));
  }

  void _openLightbox(LookDetailData data) {
    final l10n = AppLocalizations.of(context)!;
    showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        child: Padding(
          padding: const EdgeInsets.all(BeautySpacing.gutter),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(data.title ?? l10n.homeLookFallbackTitle),
              const SizedBox(height: BeautySpacing.space12),
              const SizedBox(
                height: 240,
                child: Center(child: Icon(LucideIcons.image, size: 64)),
              ),
              TextButton(
                onPressed: () => Navigator.of(dialogContext).pop(),
                child: Text(l10n.designCancel),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = BeautyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(_data?.title ?? l10n.lookDetailTitle),
        leading: widget.onBack == null
            ? null
            : AppIconButton(
                semanticLabel: l10n.designBack,
                icon: const Icon(LucideIcons.arrowRight),
                onPressed: widget.onBack,
              ),
        actions: [
          if (_data != null) ...[
            AppIconButton(
              semanticLabel: l10n.lookDetailSaveLabel,
              icon: Icon(
                _saved ? LucideIcons.bookmarkCheck : LucideIcons.bookmark,
              ),
              onPressed: _toggleSave,
            ),
            if (_data!.sharePath != null)
              AppIconButton(
                semanticLabel: l10n.lookDetailShareLabel,
                icon: const Icon(LucideIcons.share2),
                onPressed: () => _shareLook(_data!),
              ),
            if (kSafetyReportEnabled && widget.onReportLook != null)
              AppIconButton(
                semanticLabel: l10n.lookDetailReportLabel,
                icon: const Icon(LucideIcons.flag),
                onPressed: () => widget.onReportLook!(widget.lookId),
              ),
          ],
        ],
      ),
      body: SafeArea(
        top: false,
        child: AsyncStateView<LookDetailData>(
          status: _status,
          data: _data,
          onRetry: _load,
          dataBuilder: (context, data) {
            final activeServices = data.activeLinkedServices;
            final selectedService = activeServices
                .where((s) => s.branchId == _selectedBranchId)
                .firstOrNull;
            final activeBranches = <String, String>{
              for (final s in activeServices) s.branchId: s.branchName,
            };

            return ListView(
              padding: const EdgeInsets.all(BeautySpacing.gutter),
              children: [
                InkWell(
                  borderRadius: BeautyRadii.lg,
                  onTap: () => _openLightbox(data),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.surfaceMuted,
                      borderRadius: BeautyRadii.lg,
                    ),
                    child: const SizedBox(
                      height: 220,
                      child: Center(
                        child: Icon(LucideIcons.sparkles, size: 48),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: BeautySpacing.space12),
                AppCard(
                  onPressed: widget.onOpenBrand == null
                      ? null
                      : () => widget.onOpenBrand!(data.brandId),
                  child: Row(
                    children: [
                      const Icon(LucideIcons.store),
                      const SizedBox(width: BeautySpacing.space12),
                      Expanded(
                        child: Text(
                          data.brandName,
                          style: textTheme.titleSmall,
                        ),
                      ),
                      const Icon(LucideIcons.chevronLeft),
                    ],
                  ),
                ),
                if (data.isActuallyBookable && activeBranches.length > 1) ...[
                  const SizedBox(height: BeautySpacing.space12),
                  Text(l10n.lookDetailBranchLabel, style: textTheme.titleSmall),
                  const SizedBox(height: BeautySpacing.space8),
                  Wrap(
                    spacing: BeautySpacing.space8,
                    children: [
                      for (final entry in activeBranches.entries)
                        ChoiceChip(
                          label: Text(entry.value),
                          selected: _selectedBranchId == entry.key,
                          onSelected: (_) =>
                              setState(() => _selectedBranchId = entry.key),
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: BeautySpacing.space12),
                LookPreviewCard(
                  title: data.title ?? l10n.homeLookFallbackTitle,
                  caption: data.caption,
                  categoryName: data.categoryName,
                  isLinked: data.isLinked,
                  bookableNow: data.isActuallyBookable,
                  priceAmount: selectedService?.priceAmount,
                  durationMinutes: selectedService?.durationMin,
                  onBook: selectedService == null || widget.onBookLook == null
                      ? null
                      : () => widget.onBookLook!(
                          data.brandId,
                          selectedService.branchId,
                          selectedService.branchServiceId,
                        ),
                  onViewServices: widget.onOpenBrand == null
                      ? null
                      : () => widget.onOpenBrand!(data.brandId),
                ),
                if (data.otherWorks.isNotEmpty) ...[
                  const SizedBox(height: BeautySpacing.space20),
                  Text(
                    l10n.lookDetailOtherWorksTitle,
                    style: textTheme.titleLarge,
                  ),
                  const SizedBox(height: BeautySpacing.space8),
                  for (final work in data.otherWorks) ...[
                    AppCard(
                      onPressed: widget.onOpenOtherLook == null
                          ? null
                          : () => widget.onOpenOtherLook!(work.id),
                      child: Row(
                        children: [
                          const Icon(LucideIcons.image),
                          const SizedBox(width: BeautySpacing.space12),
                          Expanded(
                            child: Text(
                              work.title ?? l10n.homeLookFallbackTitle,
                              style: textTheme.bodyMedium,
                            ),
                          ),
                          const Icon(LucideIcons.chevronLeft),
                        ],
                      ),
                    ),
                    const SizedBox(height: BeautySpacing.space8),
                  ],
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}
