import 'package:beauty/core/flags/feature_flags.dart';
import 'package:beauty/core/format/money.dart';
import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/decorations.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/discovery/collections/presentation/editorial_collections_rail.dart';
import 'package:beauty/features/discovery/home/data/home_repository.dart';
import 'package:beauty/features/discovery/home/domain/home_models.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

class HomeScreen extends ConsumerStatefulWidget {
  const HomeScreen({
    this.onSignIn,
    this.onOpenNotifications,
    this.onOpenCategory,
    this.onOpenLook,
    this.onOpenBrand,
    this.onRebook,
    super.key,
  });

  final VoidCallback? onSignIn;
  final VoidCallback? onOpenNotifications;
  final ValueChanged<String>? onOpenCategory;
  final ValueChanged<String>? onOpenLook;
  final ValueChanged<String>? onOpenBrand;
  final ValueChanged<HomeRebookSuggestion>? onRebook;

  @override
  ConsumerState<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends ConsumerState<HomeScreen> {
  AsyncViewStatus _status = AsyncViewStatus.loading;
  HomeFeedData? _data;
  String? _selectedAreaId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({String? areaId}) async {
    setState(() => _status = AsyncViewStatus.loading);
    try {
      final data = await ref
          .read(homeRepositoryProvider)
          .fetchHome(areaId: areaId);
      if (!mounted) return;
      setState(() {
        _data = data;
        _selectedAreaId = areaId;
        _status = AsyncViewStatus.data;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _status = AsyncViewStatus.error);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = BeautyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;
    final collectionsEnabled = ref
        .watch(featureFlagsProvider)
        .value
        .isEnabled('editorial_collections_rail');
    final isAuthenticated = _data?.isAuthenticated ?? false;

    return Scaffold(
      appBar: AppBar(
        title: Semantics(
          header: true,
          label: l10n.appTitle,
          child: const Wordmark(size: WordmarkSize.sm, foil: true),
        ),
        actions: [
          if (isAuthenticated && widget.onOpenNotifications != null)
            AppIconButton(
              semanticLabel: l10n.homeNotificationsLabel,
              icon: const Icon(LucideIcons.bell),
              onPressed: widget.onOpenNotifications,
            ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: AsyncStateView<HomeFeedData>(
          status: _status,
          data: _data,
          onRetry: () => _load(areaId: _selectedAreaId),
          dataBuilder: (context, data) => RefreshIndicator(
            onRefresh: () => _load(areaId: _selectedAreaId),
            child: ListView(
              padding: const EdgeInsets.all(BeautySpacing.gutter),
              children: [
                if (!data.isAuthenticated) ...[
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          l10n.homeGuestBannerTitle,
                          style: textTheme.titleSmall,
                        ),
                        const SizedBox(height: BeautySpacing.space4),
                        Text(
                          l10n.homeGuestBannerBody,
                          style: textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                        if (widget.onSignIn != null) ...[
                          const SizedBox(height: BeautySpacing.space8),
                          AppButton(
                            label: l10n.homeSignInCta,
                            size: AppButtonSize.sm,
                            variant: AppButtonVariant.outline,
                            onPressed: widget.onSignIn,
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: BeautySpacing.space12),
                ],
                if (data.areas.isNotEmpty) ...[
                  SizedBox(
                    height: 44,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        Padding(
                          padding: const EdgeInsetsDirectional.only(
                            end: BeautySpacing.space8,
                          ),
                          child: ChoiceChip(
                            label: Text(l10n.homeAllAreas),
                            selected: _selectedAreaId == null,
                            onSelected: (_) => _load(),
                          ),
                        ),
                        for (final area in data.areas)
                          Padding(
                            padding: const EdgeInsetsDirectional.only(
                              end: BeautySpacing.space8,
                            ),
                            child: ChoiceChip(
                              label: Text(area.nameAr),
                              selected: _selectedAreaId == area.id,
                              onSelected: (_) => _load(areaId: area.id),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: BeautySpacing.space16),
                ],
                if (data.heroBanner != null) ...[
                  _EditorialHeroCard(banner: data.heroBanner!),
                  const SizedBox(height: BeautySpacing.space16),
                ],
                if (data.rebookSuggestion != null) ...[
                  AppCard(
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                l10n.homeRebookTitle,
                                style: textTheme.titleSmall,
                              ),
                              Text(
                                l10n.homeRebookBody(
                                  data.rebookSuggestion!.code,
                                ),
                                style: textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: BeautySpacing.space8),
                        AppButton(
                          label: l10n.homeRebookCta,
                          size: AppButtonSize.sm,
                          onPressed: widget.onRebook == null
                              ? null
                              : () => widget.onRebook!(data.rebookSuggestion!),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: BeautySpacing.space16),
                ],
                Text(l10n.homeCategoriesTitle, style: textTheme.titleLarge),
                const SizedBox(height: BeautySpacing.space8),
                if (data.categories.isEmpty)
                  _SectionEmptyNote(text: l10n.homeCategoriesEmpty)
                else
                  Wrap(
                    spacing: BeautySpacing.space8,
                    runSpacing: BeautySpacing.space8,
                    children: [
                      for (final cat in data.categories)
                        ActionChip(
                          label: Text(cat.nameAr),
                          onPressed: widget.onOpenCategory == null
                              ? null
                              : () => widget.onOpenCategory!(cat.id),
                        ),
                    ],
                  ),
                const SizedBox(height: BeautySpacing.space20),
                const EditorialCollectionsRail(),
                if (collectionsEnabled && data.collections.isNotEmpty) ...[
                  Text(l10n.homeCollectionsTitle, style: textTheme.titleLarge),
                  const SizedBox(height: BeautySpacing.space8),
                  for (final col in data.collections) ...[
                    _EditorialHeroCard(banner: col),
                    const SizedBox(height: BeautySpacing.space8),
                  ],
                  const SizedBox(height: BeautySpacing.space12),
                ],
                Text(l10n.homeTrendingLooksTitle, style: textTheme.titleLarge),
                const SizedBox(height: BeautySpacing.space8),
                if (data.trendingLooks.isEmpty)
                  _SectionEmptyNote(text: l10n.homeTrendingLooksEmpty)
                else
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: 2,
                          crossAxisSpacing: BeautySpacing.space12,
                          mainAxisSpacing: BeautySpacing.space12,
                          childAspectRatio: 0.78,
                        ),
                    itemCount: data.trendingLooks.length,
                    itemBuilder: (context, index) {
                      final look = data.trendingLooks[index];
                      return _LookGridTile(
                        look: look,
                        onTap: widget.onOpenLook == null
                            ? null
                            : () => widget.onOpenLook!(look.id),
                      );
                    },
                  ),
                const SizedBox(height: BeautySpacing.space20),
                Text(l10n.homeArtistsTitle, style: textTheme.titleLarge),
                const SizedBox(height: BeautySpacing.space8),
                if (data.artists.isEmpty)
                  _SectionEmptyNote(text: l10n.homeArtistsEmpty)
                else
                  for (final artist in data.artists) ...[
                    _BrandSummaryCard(
                      brand: artist,
                      onTap: widget.onOpenBrand == null
                          ? null
                          : () => widget.onOpenBrand!(artist.id),
                    ),
                    const SizedBox(height: BeautySpacing.space8),
                  ],
                const SizedBox(height: BeautySpacing.space20),
                Text(l10n.homeCentersTitle, style: textTheme.titleLarge),
                const SizedBox(height: BeautySpacing.space8),
                if (data.centers.isEmpty)
                  _SectionEmptyNote(text: l10n.homeCentersEmpty)
                else
                  for (final center in data.centers) ...[
                    _BrandSummaryCard(
                      brand: center,
                      onTap: widget.onOpenBrand == null
                          ? null
                          : () => widget.onOpenBrand!(center.id),
                    ),
                    const SizedBox(height: BeautySpacing.space8),
                  ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EditorialHeroCard extends StatelessWidget {
  const _EditorialHeroCard({required this.banner});

  final HomeEditorialBanner banner;

  @override
  Widget build(BuildContext context) {
    final colors = BeautyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.plumDeep,
        borderRadius: BeautyRadii.lg,
      ),
      child: Padding(
        padding: const EdgeInsets.all(BeautySpacing.space20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              banner.title,
              style: textTheme.headlineSmall?.copyWith(color: colors.champagne),
            ),
            if (banner.subtitle != null &&
                banner.subtitle!.trim().isNotEmpty) ...[
              const SizedBox(height: BeautySpacing.space8),
              Text(
                banner.subtitle!,
                style: textTheme.bodyMedium?.copyWith(
                  color: colors.champagne.withValues(alpha: 0.9),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _LookGridTile extends StatelessWidget {
  const _LookGridTile({required this.look, this.onTap});

  final HomeLookCardItem look;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = BeautyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;
    final l10n = AppLocalizations.of(context)!;
    return InkWell(
      borderRadius: BeautyRadii.md,
      onTap: onTap,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surfaceCard,
          borderRadius: BeautyRadii.md,
          border: Border.all(color: colors.divider),
        ),
        child: Padding(
          padding: const EdgeInsets.all(BeautySpacing.space12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.surfaceMuted,
                    borderRadius: BeautyRadii.sm,
                  ),
                  child: const Center(child: Icon(LucideIcons.sparkles)),
                ),
              ),
              const SizedBox(height: BeautySpacing.space8),
              Text(
                look.title ?? l10n.homeLookFallbackTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: textTheme.titleSmall,
              ),
              if (look.bookableNow && look.minPriceAmount != null) ...[
                const SizedBox(height: BeautySpacing.space4),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.surfaceAccent,
                      borderRadius: BeautyRadii.pill,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: BeautySpacing.space8,
                        vertical: BeautySpacing.space4,
                      ),
                      child: Text(
                        formatEgp((look.minPriceAmount! * 100).round()),
                        style: textTheme.labelSmall,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _BrandSummaryCard extends StatelessWidget {
  const _BrandSummaryCard({required this.brand, this.onTap});

  final HomeBrandSummary brand;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colors = BeautyTokens.of(context);
    return AppCard(
      onPressed: onTap,
      child: Row(
        children: [
          DecoratedBox(
            decoration: BoxDecoration(
              color: colors.surfaceMuted,
              borderRadius: BeautyRadii.md,
            ),
            child: const SizedBox.square(
              dimension: 48,
              child: Icon(LucideIcons.store),
            ),
          ),
          const SizedBox(width: BeautySpacing.space12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(brand.name, style: textTheme.titleSmall),
                if (brand.minPrice != null)
                  Text(
                    formatEgp((brand.minPrice! * 100).round()),
                    style: textTheme.bodySmall?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
              ],
            ),
          ),
          const Icon(LucideIcons.chevronLeft),
        ],
      ),
    );
  }
}

class _SectionEmptyNote extends StatelessWidget {
  const _SectionEmptyNote({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = BeautyTokens.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceMuted,
        borderRadius: BeautyRadii.md,
      ),
      child: Padding(
        padding: const EdgeInsets.all(BeautySpacing.space12),
        child: Text(
          text,
          style: Theme.of(context).textTheme.bodySmall
              ?.copyWith(color: colors.onSurfaceVariant),
        ),
      ),
    );
  }
}
