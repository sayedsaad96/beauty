import 'package:beauty/core/analytics/impression_tracker.dart';
import 'package:beauty/core/format/money.dart';
import 'package:beauty/core/links/attribution_token_store.dart';
import 'package:beauty/core/links/link_resolver.dart';
import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/brand_profile/data/brand_profile_repository.dart';
import 'package:beauty/features/brand_profile/domain/brand_profile_models.dart';
import 'package:beauty/features/follow/presentation/follow_button.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:uuid/uuid.dart';

class BrandProfileScreen extends ConsumerStatefulWidget {
  const BrandProfileScreen({
    this.brandId,
    this.slug,
    this.linkDomain = 'beauty.example',
    this.fromShareLink = false,
    this.attributionToken,
    this.onBack,
    this.onBookService,
    this.onOpenLook,
    this.onReportReview,
    super.key,
  });

  final String? brandId;
  final String? slug;
  final String linkDomain;
  final bool fromShareLink;
  final String? attributionToken;
  final VoidCallback? onBack;
  final void Function(String brandId, String branchId, String branchServiceId)?
  onBookService;
  final ValueChanged<String>? onOpenLook;
  final ValueChanged<String>? onReportReview;

  @override
  ConsumerState<BrandProfileScreen> createState() => _BrandProfileScreenState();
}

class _BrandProfileScreenState extends ConsumerState<BrandProfileScreen> {
  final _uuid = const Uuid();
  AsyncViewStatus _status = AsyncViewStatus.loading;
  BrandProfileData? _data;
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
      final repo = ref.read(brandProfileRepositoryProvider);
      final data = widget.brandId != null && widget.brandId!.isNotEmpty
          ? await repo.fetchById(widget.brandId!)
          : await repo.fetchBySlug(widget.slug ?? '');
      if (!mounted) return;
      if (data == null) {
        setState(() {
          _data = null;
          _status = AsyncViewStatus.empty;
        });
        return;
      }
      final defaultBranch =
          !data.pricesDifferAcrossBranches && data.branches.length == 1
          ? data.branches.first.id
          : (data.pricesDifferAcrossBranches
                ? null
                : data.branches.firstOrNull?.id);
      setState(() {
        _data = data;
        _saved = data.isSaved;
        _selectedBranchId = defaultBranch;
        _status = AsyncViewStatus.data;
      });
      final store = ref.read(attributionTokenStoreProvider);
      final incomingToken = widget.attributionToken;
      if (incomingToken != null && incomingToken.isNotEmpty) {
        await store.save(
          brandId: data.id,
          token: incomingToken,
          sourceKind: widget.fromShareLink ? 'SHARE_LINK' : 'DISCOVERY',
        );
      } else if (!widget.fromShareLink &&
          !(await store.hasShareAttributionForBrand(data.id))) {
        final token = await repo.recordDiscoveryTouch(
          data.id,
          intentId: _uuid.v4(),
        );
        if (token != null && token.isNotEmpty) {
          await store.save(
            brandId: data.id,
            token: token,
            sourceKind: 'DISCOVERY',
          );
        }
      }
      ref
          .read(impressionTrackerProvider)
          .record(ImpressionEventName.brandProfileViewed, data.id);
    } catch (_) {
      if (!mounted) return;
      setState(() => _status = AsyncViewStatus.error);
    }
  }

  Future<void> _toggleSave(BrandProfileData data) async {
    final prev = _saved;
    setState(() => _saved = !prev);
    final res = await ref
        .read(brandProfileRepositoryProvider)
        .setSaved(brandId: data.id, saved: !prev, intentId: _uuid.v4());
    if (!mounted) return;
    if (!res.isSuccess) setState(() => _saved = prev);
  }

  Future<void> _openWhatsApp(BrandProfileData data) async {
    final phone = data.whatsappE164?.replaceAll(RegExp(r'[^0-9]'), '');
    if (phone == null || phone.isEmpty) return;
    final l10n = AppLocalizations.of(context)!;
    final msg = Uri.encodeComponent(
      l10n.brandProfileWhatsappPrefill(data.name),
    );
    final uri = Uri.parse('https://wa.me/$phone?text=$msg');
    await ref.read(externalUrlLauncherProvider)(uri);
  }

  Future<void> _shareBrand(BrandProfileData data) async {
    final url = buildShareUrl(
      linkDomain: widget.linkDomain,
      sharePath: data.sharePath,
      defaultPrefix: '/b/',
    );
    if (url == null) return;
    await SharePlus.instance.share(ShareParams(text: url));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = BeautyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;

    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: Text(_data?.name ?? l10n.brandProfileTitle),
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
                semanticLabel: l10n.brandProfileSaveLabel,
                icon: Icon(
                  _saved ? LucideIcons.bookmarkCheck : LucideIcons.bookmark,
                ),
                onPressed: () => _toggleSave(_data!),
              ),
              if (_data!.sharePath != null)
                AppIconButton(
                  semanticLabel: l10n.brandProfileShareLabel,
                  icon: const Icon(LucideIcons.share2),
                  onPressed: () => _shareBrand(_data!),
                ),
            ],
          ],
          bottom: _status == AsyncViewStatus.data
              ? TabBar(
                  isScrollable: true,
                  tabs: [
                    Tab(text: l10n.brandProfileTabServices),
                    Tab(text: l10n.brandProfileTabWorks),
                    Tab(text: l10n.brandProfileTabReviews),
                    Tab(text: l10n.brandProfileTabBranches),
                  ],
                )
              : null,
        ),
        body: SafeArea(
          top: false,
          child: AsyncStateView<BrandProfileData>(
            status: _status,
            data: _data,
            message: l10n.brandProfileUnavailable,
            onRetry: _load,
            dataBuilder: (context, data) => Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(BeautySpacing.gutter),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (data.description != null &&
                          data.description!.trim().isNotEmpty) ...[
                        Text(data.description!, style: textTheme.bodyMedium),
                        const SizedBox(height: BeautySpacing.space8),
                      ],
                      Text(
                        data.hasSufficientRatings
                            ? l10n.exploreVerifiedRating(
                                data.verifiedRatingAverage!.toStringAsFixed(1),
                                data.verifiedRatingCount,
                              )
                            : l10n.exploreInsufficientRatings,
                        style: textTheme.labelMedium?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      if (data.whatsappE164 != null) ...[
                        const SizedBox(height: BeautySpacing.space8),
                        AppButton(
                          label: l10n.brandProfileWhatsappCta,
                          variant: AppButtonVariant.outline,
                          onPressed: () => _openWhatsApp(data),
                        ),
                      ],
                      FollowButton(brandId: data.id),
                    ],
                  ),
                ),
                Expanded(
                  child: TabBarView(
                    children: [
                      _buildServicesTab(context, data),
                      _buildWorksTab(context, data),
                      _buildReviewsTab(context, data),
                      _buildBranchesTab(context, data),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildServicesTab(BuildContext context, BrandProfileData data) {
    final l10n = AppLocalizations.of(context)!;
    final colors = BeautyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;
    final needsBranchChoice =
        data.pricesDifferAcrossBranches && _selectedBranchId == null;
    final visibleServices = _selectedBranchId == null
        ? const <BrandProfileService>[]
        : data.services
              .where((s) => s.branchId == _selectedBranchId)
              .toList(growable: false);

    return ListView(
      padding: const EdgeInsets.all(BeautySpacing.gutter),
      children: [
        if (data.branches.length > 1) ...[
          Wrap(
            spacing: BeautySpacing.space8,
            children: [
              for (final branch in data.branches)
                ChoiceChip(
                  label: Text(branch.name),
                  selected: _selectedBranchId == branch.id,
                  onSelected: (_) =>
                      setState(() => _selectedBranchId = branch.id),
                ),
            ],
          ),
          const SizedBox(height: BeautySpacing.space12),
        ],
        if (needsBranchChoice)
          DecoratedBox(
            decoration: BoxDecoration(
              color: colors.warningContainer,
              borderRadius: BeautyRadii.md,
            ),
            child: Padding(
              padding: const EdgeInsets.all(BeautySpacing.space12),
              child: Text(
                l10n.brandProfilePriceDiffersByBranch,
                style: textTheme.bodyMedium?.copyWith(color: colors.warning),
              ),
            ),
          )
        else if (visibleServices.isEmpty)
          EmptyState(message: l10n.brandProfileNoServices)
        else
          for (final svc in visibleServices) ...[
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(svc.name, style: textTheme.titleMedium),
                  const SizedBox(height: BeautySpacing.space4),
                  Text(
                    '${formatEgp((svc.priceAmount * 100).round())} · ${l10n.lookPreviewDurationMinutes(svc.durationMin)}',
                    style: textTheme.bodySmall,
                  ),
                  const SizedBox(height: BeautySpacing.space8),
                  Wrap(
                    spacing: BeautySpacing.space8,
                    children: [
                      if (svc.hasDeposit)
                        Chip(label: Text(l10n.brandProfileDepositRequired)),
                      if (svc.requiresApproval)
                        Chip(label: Text(l10n.brandProfileApprovalRequired)),
                      if (svc.acceptsHome)
                        Chip(label: Text(l10n.exploreLocationHome)),
                    ],
                  ),
                  const SizedBox(height: BeautySpacing.space8),
                  AppButton(
                    label: l10n.lookPreviewBookCta,
                    size: AppButtonSize.sm,
                    onPressed: widget.onBookService == null
                        ? null
                        : () => widget.onBookService!(
                            data.id,
                            svc.branchId,
                            svc.branchServiceId,
                          ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: BeautySpacing.space12),
          ],
      ],
    );
  }

  Widget _buildWorksTab(BuildContext context, BrandProfileData data) {
    final l10n = AppLocalizations.of(context)!;
    if (data.works.isEmpty) {
      return Center(child: EmptyState(message: l10n.brandProfileNoWorks));
    }
    return ListView(
      padding: const EdgeInsets.all(BeautySpacing.gutter),
      children: [
        for (final work in data.works) ...[
          AppCard(
            onPressed: widget.onOpenLook == null
                ? null
                : () => widget.onOpenLook!(work.id),
            child: Row(
              children: [
                const Icon(LucideIcons.image),
                const SizedBox(width: BeautySpacing.space12),
                Expanded(child: Text(work.title ?? l10n.homeLookFallbackTitle)),
                const Icon(LucideIcons.chevronLeft),
              ],
            ),
          ),
          const SizedBox(height: BeautySpacing.space8),
        ],
      ],
    );
  }

  Widget _buildReviewsTab(BuildContext context, BrandProfileData data) {
    final l10n = AppLocalizations.of(context)!;
    if (data.reviews.isEmpty) {
      return Center(
        child: EmptyState(message: l10n.exploreInsufficientRatings),
      );
    }
    return ListView(
      padding: const EdgeInsets.all(BeautySpacing.gutter),
      children: [
        for (final rev in data.reviews) ...[
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      rev.authorName,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    Text('${rev.rating} / 5'),
                  ],
                ),
                if (rev.body != null && rev.body!.trim().isNotEmpty) ...[
                  const SizedBox(height: BeautySpacing.space4),
                  Text(rev.body!),
                ],
                if (rev.replyBody != null &&
                    rev.replyBody!.trim().isNotEmpty) ...[
                  const SizedBox(height: BeautySpacing.space8),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: BeautyTokens.of(context).surfaceMuted,
                      borderRadius: BeautyRadii.sm,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(BeautySpacing.space8),
                      child: Text(rev.replyBody!),
                    ),
                  ),
                ],
                if (widget.onReportReview != null) ...[
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: TextButton(
                      onPressed: () => widget.onReportReview!(rev.id),
                      child: Text(l10n.lookDetailReportLabel),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: BeautySpacing.space12),
        ],
      ],
    );
  }

  Widget _buildBranchesTab(BuildContext context, BrandProfileData data) {
    final l10n = AppLocalizations.of(context)!;
    return ListView(
      padding: const EdgeInsets.all(BeautySpacing.gutter),
      children: [
        for (final branch in data.branches) ...[
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  branch.name,
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                if (branch.addressText != null) Text(branch.addressText!),
                if (branch.hours.isNotEmpty) ...[
                  const SizedBox(height: BeautySpacing.space8),
                  for (final h in branch.hours)
                    Text('${h.opensAt} - ${h.closesAt}'),
                ],
                if (branch.coverageAreas.isNotEmpty) ...[
                  const SizedBox(height: BeautySpacing.space8),
                  Text(
                    l10n.brandProfileHomeCoverageTitle,
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  for (final c in branch.coverageAreas)
                    Text(
                      '${c.areaName}: ${formatEgp((c.travelFeeAmount * 100).round())}',
                    ),
                ],
              ],
            ),
          ),
          const SizedBox(height: BeautySpacing.space12),
        ],
      ],
    );
  }
}
