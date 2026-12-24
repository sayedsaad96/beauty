import 'dart:async';

import 'package:beauty/core/format/money.dart';
import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/form_fields.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/search/data/search_repository.dart';
import 'package:beauty/features/search/domain/search_models.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

class ExploreScreen extends ConsumerStatefulWidget {
  const ExploreScreen({
    this.initialCategoryId,
    this.onOpenLook,
    this.onOpenBrand,
    super.key,
  });

  final String? initialCategoryId;
  final ValueChanged<String>? onOpenLook;
  final ValueChanged<String>? onOpenBrand;

  @override
  ConsumerState<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends ConsumerState<ExploreScreen> {
  final _searchCtrl = TextEditingController();
  Timer? _debounce;
  SearchReferenceData _refData = const SearchReferenceData(
    areas: [],
    categories: [],
  );
  late SearchFilterState _filter;
  AsyncViewStatus _status = AsyncViewStatus.loading;
  List<SearchCatalogItem> _items = const [];
  Map<String, dynamic>? _nextCursor;
  bool _loadingMore = false;

  @override
  void initState() {
    super.initState();
    _filter = SearchFilterState(categoryId: widget.initialCategoryId);
    _init();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    try {
      _refData = await ref.read(searchRepositoryProvider).fetchReferenceData();
    } catch (_) {
      // Reference chips are optional; proceed with search.
    }
    if (!mounted) return;
    await _runSearch(reset: true);
  }

  void _onQueryChanged(String value) {
    _debounce?.cancel();
    // 300ms search debounce (non-motion timer).
    _debounce = Timer(const Duration(microseconds: 300000), () {
      _filter = _filter.copyWith(query: value);
      _runSearch(reset: true);
    });
  }

  Future<void> _runSearch({required bool reset}) async {
    if (reset) {
      setState(() => _status = AsyncViewStatus.loading);
    } else {
      setState(() => _loadingMore = true);
    }
    try {
      final page = await ref
          .read(searchRepositoryProvider)
          .search(_filter, cursor: reset ? null : _nextCursor);
      if (!mounted) return;
      final combined = reset ? page.items : [..._items, ...page.items];
      setState(() {
        _items = combined;
        _nextCursor = page.nextCursor;
        _loadingMore = false;
        _status = combined.isEmpty
            ? AsyncViewStatus.empty
            : AsyncViewStatus.data;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadingMore = false;
        _status = AsyncViewStatus.error;
      });
    }
  }

  Future<void> _openFilters() async {
    final updated = await showModalBottomSheet<SearchFilterState>(
      context: context,
      isScrollControlled: true,
      builder: (_) =>
          _SearchFilterSheet(initial: _filter, areas: _refData.areas),
    );
    if (updated == null || !mounted) return;
    setState(() => _filter = updated);
    await _runSearch(reset: true);
  }

  void _resetAll() {
    _debounce?.cancel();
    _searchCtrl.clear();
    setState(() => _filter = _filter.resetFilters());
    _runSearch(reset: true);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = BeautyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(l10n.exploreTitle),
        actions: [
          AppIconButton(
            semanticLabel: l10n.exploreFilterButton,
            icon: const Icon(LucideIcons.slidersHorizontal),
            onPressed: _openFilters,
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                BeautySpacing.gutter,
                BeautySpacing.space8,
                BeautySpacing.gutter,
                BeautySpacing.space8,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  AppTextField(
                    label: l10n.exploreSearchHint,
                    controller: _searchCtrl,
                    onChanged: _onQueryChanged,
                  ),
                  const SizedBox(height: BeautySpacing.space12),
                  SegmentedButton<String>(
                    segments: [
                      ButtonSegment(
                        value: 'LOOK',
                        label: Text(l10n.exploreTabLooks),
                      ),
                      ButtonSegment(
                        value: 'BRAND',
                        label: Text(l10n.exploreTabBrands),
                      ),
                    ],
                    selected: {_filter.kind},
                    onSelectionChanged: (values) {
                      setState(
                        () => _filter = _filter.copyWith(kind: values.first),
                      );
                      _runSearch(reset: true);
                    },
                  ),
                  if (_refData.categories.isNotEmpty) ...[
                    const SizedBox(height: BeautySpacing.space8),
                    SizedBox(
                      height: 40,
                      child: ListView(
                        scrollDirection: Axis.horizontal,
                        children: [
                          Padding(
                            padding: const EdgeInsetsDirectional.only(
                              end: BeautySpacing.space8,
                            ),
                            child: ChoiceChip(
                              label: Text(l10n.exploreAllCategories),
                              selected: _filter.categoryId == null,
                              onSelected: (_) {
                                setState(
                                  () => _filter = _filter.copyWith(
                                    clearCategory: true,
                                  ),
                                );
                                _runSearch(reset: true);
                              },
                            ),
                          ),
                          for (final cat in _refData.categories)
                            Padding(
                              padding: const EdgeInsetsDirectional.only(
                                end: BeautySpacing.space8,
                              ),
                              child: ChoiceChip(
                                label: Text(cat.nameAr),
                                selected: _filter.categoryId == cat.id,
                                onSelected: (_) {
                                  setState(
                                    () => _filter = _filter.copyWith(
                                      categoryId: cat.id,
                                    ),
                                  );
                                  _runSearch(reset: true);
                                },
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            Expanded(
              child: _status == AsyncViewStatus.empty
                  ? Center(
                      child: Padding(
                        padding: const EdgeInsets.all(BeautySpacing.gutter),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            EmptyState(message: l10n.exploreEmptyMessage),
                            const SizedBox(height: BeautySpacing.space12),
                            AppButton(
                              label: l10n.exploreResetFilters,
                              variant: AppButtonVariant.outline,
                              onPressed: _resetAll,
                            ),
                          ],
                        ),
                      ),
                    )
                  : AsyncStateView<List<SearchCatalogItem>>(
                      status: _status,
                      data: _items,
                      onRetry: () => _runSearch(reset: true),
                      dataBuilder: (context, items) => ListView(
                        padding: const EdgeInsets.all(BeautySpacing.gutter),
                        children: [
                          for (final item in items) ...[
                            AppCard(
                              onPressed: () {
                                if (item.isLook) {
                                  widget.onOpenLook?.call(item.refId);
                                } else {
                                  widget.onOpenBrand?.call(item.brandId);
                                }
                              },
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Text(item.name, style: textTheme.titleMedium),
                                  const SizedBox(height: BeautySpacing.space4),
                                  if (item.minPrice != null)
                                    Text(
                                      formatEgp((item.minPrice! * 100).round()),
                                      style: textTheme.bodySmall?.copyWith(
                                        color: colors.onSurfaceVariant,
                                      ),
                                    ),
                                  if (!item.isLook) ...[
                                    const SizedBox(
                                      height: BeautySpacing.space4,
                                    ),
                                    Text(
                                      item.verifiedRatingCount >=
                                                  _refData.ratingMinThreshold &&
                                              item.verifiedRatingAverage != null
                                          ? l10n.exploreVerifiedRating(
                                              item.verifiedRatingAverage!
                                                  .toStringAsFixed(1),
                                              item.verifiedRatingCount,
                                            )
                                          : l10n.exploreInsufficientRatings,
                                      style: textTheme.labelSmall?.copyWith(
                                        color: colors.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            const SizedBox(height: BeautySpacing.space12),
                          ],
                          if (_nextCursor != null)
                            AppButton(
                              label: l10n.exploreLoadMore,
                              variant: AppButtonVariant.outline,
                              loading: _loadingMore,
                              onPressed: () => _runSearch(reset: false),
                            ),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SearchFilterSheet extends StatefulWidget {
  const _SearchFilterSheet({required this.initial, required this.areas});

  final SearchFilterState initial;
  final List<SearchCatalogOption> areas;

  @override
  State<_SearchFilterSheet> createState() => _SearchFilterSheetState();
}

class _SearchFilterSheetState extends State<_SearchFilterSheet> {
  String? _areaId;
  String? _locationMode;
  late final TextEditingController _minCtrl;
  late final TextEditingController _maxCtrl;

  @override
  void initState() {
    super.initState();
    _areaId = widget.initial.areaId;
    _locationMode = widget.initial.locationMode;
    _minCtrl = TextEditingController(
      text: widget.initial.priceMin?.toString() ?? '',
    );
    _maxCtrl = TextEditingController(
      text: widget.initial.priceMax?.toString() ?? '',
    );
  }

  @override
  void dispose() {
    _minCtrl.dispose();
    _maxCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = BeautyTokens.of(context);
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          BeautySpacing.gutter,
          BeautySpacing.gutter,
          BeautySpacing.gutter,
          BeautySpacing.gutter + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.exploreFilterTitle,
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: BeautySpacing.space4),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.surfaceMuted,
                  borderRadius: BeautyRadii.md,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(BeautySpacing.space8),
                  child: Text(
                    l10n.exploreFilterAvailabilityNote,
                    style: Theme.of(context).textTheme.bodySmall
                        ?.copyWith(color: colors.onSurfaceVariant),
                  ),
                ),
              ),
              const SizedBox(height: BeautySpacing.space12),
              if (widget.areas.isNotEmpty) ...[
                DropdownButtonFormField<String?>(
                  initialValue: _areaId,
                  decoration: InputDecoration(
                    labelText: l10n.brandOnboardingAreaLabel,
                  ),
                  items: [
                    DropdownMenuItem<String?>(
                      value: null,
                      child: Text(l10n.homeAllAreas),
                    ),
                    for (final area in widget.areas)
                      DropdownMenuItem<String?>(
                        value: area.id,
                        child: Text(area.nameAr),
                      ),
                  ],
                  onChanged: (v) => setState(() => _areaId = v),
                ),
                const SizedBox(height: BeautySpacing.space12),
              ],
              Text(
                l10n.exploreLocationModeLabel,
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: BeautySpacing.space8),
              Wrap(
                spacing: BeautySpacing.space8,
                children: [
                  ChoiceChip(
                    label: Text(l10n.exploreAllLocations),
                    selected: _locationMode == null,
                    onSelected: (_) => setState(() => _locationMode = null),
                  ),
                  ChoiceChip(
                    label: Text(l10n.exploreLocationInBranch),
                    selected: _locationMode == 'IN_BRANCH',
                    onSelected: (_) =>
                        setState(() => _locationMode = 'IN_BRANCH'),
                  ),
                  ChoiceChip(
                    label: Text(l10n.exploreLocationHome),
                    selected: _locationMode == 'CLIENT_HOME',
                    onSelected: (_) =>
                        setState(() => _locationMode = 'CLIENT_HOME'),
                  ),
                ],
              ),
              const SizedBox(height: BeautySpacing.space12),
              Row(
                children: [
                  Expanded(
                    child: AppTextField(
                      label: l10n.explorePriceMinLabel,
                      controller: _minCtrl,
                      keyboardType: TextInputType.number,
                    ),
                  ),
                  const SizedBox(width: BeautySpacing.space12),
                  Expanded(
                    child: AppTextField(
                      label: l10n.explorePriceMaxLabel,
                      controller: _maxCtrl,
                      keyboardType: TextInputType.number,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: BeautySpacing.space16),
              Row(
                children: [
                  Expanded(
                    child: AppButton(
                      label: l10n.exploreResetFilters,
                      variant: AppButtonVariant.outline,
                      onPressed: () =>
                          Navigator.of(context)
                              .pop(widget.initial.resetFilters()),
                    ),
                  ),
                  const SizedBox(width: BeautySpacing.space8),
                  Expanded(
                    child: AppButton(
                      label: l10n.exploreApplyFilters,
                      onPressed: () {
                        final minVal = num.tryParse(_minCtrl.text.trim());
                        final maxVal = num.tryParse(_maxCtrl.text.trim());
                        Navigator.of(context).pop(
                          widget.initial.copyWith(
                            areaId: _areaId,
                            clearArea: _areaId == null,
                            locationMode: _locationMode,
                            clearLocationMode: _locationMode == null,
                            priceMin: minVal,
                            clearPriceMin: minVal == null,
                            priceMax: maxVal,
                            clearPriceMax: maxVal == null,
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
