import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/saves/data/saves_repository.dart';
import 'package:beauty/features/saves/domain/saves_models.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

class SavesScreen extends ConsumerStatefulWidget {
  const SavesScreen({
    this.onSignIn,
    this.onOpenLook,
    this.onOpenBrand,
    super.key,
  });

  final VoidCallback? onSignIn;
  final ValueChanged<String>? onOpenLook;
  final ValueChanged<String>? onOpenBrand;

  @override
  ConsumerState<SavesScreen> createState() => _SavesScreenState();
}

class _SavesScreenState extends ConsumerState<SavesScreen> {
  final _uuid = const Uuid();
  AsyncViewStatus _status = AsyncViewStatus.loading;
  List<SavedItemModel> _items = const [];
  List<RecentlyViewedItem> _recent = const [];
  String _proTypeFilter = 'ALL'; // ALL, MAKEUP_ARTIST, BEAUTY_CENTER

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final repo = ref.read(savesRepositoryProvider);
    if (!repo.isAuthenticated) {
      setState(() => _status = AsyncViewStatus.authExpired);
      return;
    }
    setState(() => _status = AsyncViewStatus.loading);
    try {
      final saves = await repo.fetchMySaves();
      final recent = await repo.loadRecentlyViewed();
      if (!mounted) return;
      setState(() {
        _items = saves;
        _recent = recent;
        _status = AsyncViewStatus.data;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _status = AsyncViewStatus.error);
    }
  }

  Future<void> _remove(SavedItemModel item) async {
    final prev = _items;
    setState(() {
      _items = _items
          .where(
            (x) =>
                !(x.targetType == item.targetType &&
                    x.targetId == item.targetId),
          )
          .toList();
    });
    final res = await ref
        .read(savesRepositoryProvider)
        .setSaved(
          targetType: item.targetType,
          targetId: item.targetId,
          saved: false,
          intentId: _uuid.v4(),
        );
    if (!mounted) return;
    if (!res.isSuccess) setState(() => _items = prev);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.savesTitle),
          bottom: _status == AsyncViewStatus.data
              ? TabBar(
                  tabs: [
                    Tab(text: l10n.exploreTabLooks),
                    Tab(text: l10n.savesTabProfessionals),
                  ],
                )
              : null,
        ),
        body: SafeArea(
          top: false,
          child: _status == AsyncViewStatus.authExpired
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(BeautySpacing.gutter),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(l10n.savesGuestPrompt),
                        const SizedBox(height: BeautySpacing.space12),
                        AppButton(
                          label: l10n.homeSignInCta,
                          onPressed: widget.onSignIn,
                        ),
                      ],
                    ),
                  ),
                )
              : AsyncStateView<List<SavedItemModel>>(
                  status: _status,
                  data: _items,
                  onRetry: _load,
                  dataBuilder: (context, items) {
                    final looks = items
                        .where((i) => i.isLook)
                        .toList(growable: false);
                    final pros = items
                        .where((i) {
                          if (!i.isBrand) return false;
                          if (_proTypeFilter == 'MAKEUP_ARTIST') {
                            return !i.isBeautyCenter;
                          }
                          if (_proTypeFilter == 'BEAUTY_CENTER') {
                            return i.isBeautyCenter;
                          }
                          return true;
                        })
                        .toList(growable: false);
                    return TabBarView(
                      children: [
                        _buildLooksList(context, looks),
                        _buildProsList(context, pros),
                      ],
                    );
                  },
                ),
        ),
      ),
    );
  }

  Widget _buildLooksList(BuildContext context, List<SavedItemModel> items) {
    final l10n = AppLocalizations.of(context)!;
    return ListView(
      padding: const EdgeInsets.all(BeautySpacing.gutter),
      children: [
        if (items.isEmpty)
          EmptyState(message: l10n.savesEmpty)
        else
          for (final item in items) ...[
            _SavedCard(
              title: item.available
                  ? (item.lookTitle ?? l10n.homeLookFallbackTitle)
                  : l10n.savesUnavailableItem,
              available: item.available,
              ctaLabel: item.available
                  ? (item.bookableNow
                        ? l10n.lookPreviewBookCta
                        : l10n.lookPreviewViewServicesCta)
                  : null,
              onOpen: item.available && widget.onOpenLook != null
                  ? () => widget.onOpenLook!(item.targetId)
                  : null,
              onRemove: () => _remove(item),
            ),
            const SizedBox(height: BeautySpacing.space12),
          ],
        if (_recent.isNotEmpty) ...[
          const SizedBox(height: BeautySpacing.space16),
          Text(
            l10n.savesRecentlyViewedTitle,
            style: Theme.of(context).textTheme.titleSmall,
          ),
          for (final r in _recent) Text('• ${r.title}'),
        ],
      ],
    );
  }

  Widget _buildProsList(BuildContext context, List<SavedItemModel> items) {
    final l10n = AppLocalizations.of(context)!;
    return ListView(
      padding: const EdgeInsets.all(BeautySpacing.gutter),
      children: [
        Wrap(
          spacing: BeautySpacing.space8,
          children: [
            ChoiceChip(
              label: Text(l10n.portfolioFilterAll),
              selected: _proTypeFilter == 'ALL',
              onSelected: (_) => setState(() => _proTypeFilter = 'ALL'),
            ),
            ChoiceChip(
              label: Text(l10n.homeArtistsTitle),
              selected: _proTypeFilter == 'MAKEUP_ARTIST',
              onSelected: (_) =>
                  setState(() => _proTypeFilter = 'MAKEUP_ARTIST'),
            ),
            ChoiceChip(
              label: Text(l10n.homeCentersTitle),
              selected: _proTypeFilter == 'BEAUTY_CENTER',
              onSelected: (_) =>
                  setState(() => _proTypeFilter = 'BEAUTY_CENTER'),
            ),
          ],
        ),
        const SizedBox(height: BeautySpacing.space12),
        if (items.isEmpty)
          EmptyState(message: l10n.savesEmpty)
        else
          for (final item in items) ...[
            _SavedCard(
              title: item.available
                  ? (item.brandName ?? l10n.brandProfileTitle)
                  : l10n.savesUnavailableItem,
              available: item.available,
              onOpen: item.available && widget.onOpenBrand != null
                  ? () => widget.onOpenBrand!(item.targetId)
                  : null,
              onRemove: () => _remove(item),
            ),
            const SizedBox(height: BeautySpacing.space12),
          ],
      ],
    );
  }
}

class _SavedCard extends StatelessWidget {
  const _SavedCard({
    required this.title,
    required this.available,
    this.ctaLabel,
    this.onOpen,
    required this.onRemove,
  });

  final String title;
  final bool available;
  final String? ctaLabel;
  final VoidCallback? onOpen;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = BeautyTokens.of(context);
    return Opacity(
      opacity: available ? 1 : 0.6,
      child: AppCard(
        onPressed: onOpen,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: available
                          ? colors.onSurface
                          : colors.onSurfaceVariant,
                    ),
                  ),
                  if (ctaLabel != null) Text(ctaLabel!),
                ],
              ),
            ),
            TextButton(onPressed: onRemove, child: Text(l10n.savesRemoveCta)),
          ],
        ),
      ),
    );
  }
}
