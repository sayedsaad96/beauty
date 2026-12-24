import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/collab_business/directory/data/directory_repository.dart';
import 'package:beauty/features/collab_business/directory/domain/directory_models.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

class ModelDirectoryScreen extends ConsumerStatefulWidget {
  const ModelDirectoryScreen({
    required this.brandId,
    this.onOpenProfile,
    this.onBack,
    super.key,
  });

  final String brandId;
  final ValueChanged<String>? onOpenProfile;
  final VoidCallback? onBack;

  @override
  ConsumerState<ModelDirectoryScreen> createState() =>
      _ModelDirectoryScreenState();
}

class _ModelDirectoryScreenState extends ConsumerState<ModelDirectoryScreen> {
  final _uuid = const Uuid();
  final _workTypeController = TextEditingController();

  AsyncViewStatus _status = AsyncViewStatus.loading;
  DirectoryFilter _filter = const DirectoryFilter();
  List<DirectoryAreaOption> _areas = const [];
  List<DirectoryModelSummary> _items = const [];
  int? _nextOffset;
  String? _quotaResetAt;
  bool _isQuotaReached = false;
  bool _loadingMore = false;

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    _workTypeController.dispose();
    super.dispose();
  }

  Future<void> _init() async {
    try {
      final areas = await ref.read(directoryRepositoryProvider).fetchAreas();
      if (!mounted) return;
      setState(() => _areas = areas);
    } catch (_) {
      // Directory remains usable without area names.
    }
    await _load(reset: true);
  }

  Future<void> _load({required bool reset}) async {
    if (reset) {
      setState(() {
        _status = AsyncViewStatus.loading;
        _isQuotaReached = false;
        _quotaResetAt = null;
      });
    } else {
      if (_loadingMore || _nextOffset == null || _nextOffset! > 200) return;
      setState(() => _loadingMore = true);
    }

    try {
      final res = await ref
          .read(directoryRepositoryProvider)
          .search(
            brandId: widget.brandId,
            filter: _filter,
            offset: reset ? 0 : (_nextOffset ?? 0),
            intentId: _uuid.v4(),
          );
      if (!mounted) return;
      if (res.isForbidden) {
        setState(() {
          _loadingMore = false;
          _status = AsyncViewStatus.forbidden;
        });
        return;
      }
      if (res.isQuotaReached) {
        setState(() {
          _loadingMore = false;
          _isQuotaReached = true;
          _quotaResetAt = res.quotaResetAt;
          _status = AsyncViewStatus.data;
        });
        return;
      }
      setState(() {
        _loadingMore = false;
        _items = reset ? res.items : [..._items, ...res.items];
        _nextOffset = res.nextOffset;
        _status = AsyncViewStatus.data;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadingMore = false;
        _status = AsyncViewStatus.error;
      });
    }
  }

  String _compLabel(AppLocalizations l10n, String? value) => switch (value) {
    'PAID' => l10n.directoryCompPaid,
    'TFP' => l10n.directoryCompTfp,
    'NEGOTIABLE' => l10n.directoryCompNegotiable,
    _ => l10n.directoryCompAll,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = BeautyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppTopBar(title: l10n.directoryTitle, onBack: widget.onBack),
      body: SafeArea(
        top: false,
        child: AsyncStateView<List<DirectoryModelSummary>>(
          status: _status,
          data: _items,
          onRetry: () => _load(reset: true),
          dataBuilder: (context, items) => ListView(
            padding: const EdgeInsets.all(BeautySpacing.gutter),
            children: [
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l10n.directoryFiltersTitle,
                      style: textTheme.titleSmall,
                    ),
                    const SizedBox(height: BeautySpacing.space8),
                    TextField(
                      controller: _workTypeController,
                      decoration: InputDecoration(
                        hintText: l10n.directoryWorkTypeHint,
                        prefixIcon: const ExcludeSemantics(
                          child: Icon(LucideIcons.search),
                        ),
                      ),
                      onSubmitted: (value) {
                        _filter = _filter.copyWith(
                          workType: value,
                          clearWorkType: value.trim().isEmpty,
                        );
                        _load(reset: true);
                      },
                    ),
                    const SizedBox(height: BeautySpacing.space8),
                    if (_areas.isNotEmpty)
                      DropdownButtonFormField<String?>(
                        initialValue: _filter.areaId,
                        decoration: InputDecoration(
                          labelText: l10n.homeAllAreas,
                        ),
                        items: [
                          DropdownMenuItem<String?>(
                            value: null,
                            child: Text(l10n.homeAllAreas),
                          ),
                          for (final area in _areas)
                            DropdownMenuItem<String?>(
                              value: area.id,
                              child: Text(area.name),
                            ),
                        ],
                        onChanged: (value) {
                          _filter = _filter.copyWith(
                            areaId: value,
                            clearArea: value == null,
                          );
                          _load(reset: true);
                        },
                      ),
                    const SizedBox(height: BeautySpacing.space8),
                    Wrap(
                      spacing: BeautySpacing.space8,
                      runSpacing: BeautySpacing.space4,
                      children: [
                        for (final code in const [
                          null,
                          'PAID',
                          'TFP',
                          'NEGOTIABLE',
                        ])
                          ChoiceChip(
                            label: Text(_compLabel(l10n, code)),
                            selected: _filter.compensationType == code,
                            onSelected: (_) {
                              _filter = _filter.copyWith(
                                compensationType: code,
                                clearComp: code == null,
                              );
                              _load(reset: true);
                            },
                          ),
                      ],
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(l10n.directoryOpenCallOnly),
                      value: _filter.hasOpenCall,
                      onChanged: (value) {
                        _filter = _filter.copyWith(hasOpenCall: value);
                        _load(reset: true);
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: BeautySpacing.space16),
              if (_isQuotaReached)
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.directoryQuotaTitle,
                        style: textTheme.titleMedium?.copyWith(
                          color: colors.warning,
                        ),
                      ),
                      const SizedBox(height: BeautySpacing.space4),
                      Text(l10n.directoryQuotaBody, style: textTheme.bodySmall),
                      if (_quotaResetAt != null) ...[
                        const SizedBox(height: BeautySpacing.space4),
                        Text(
                          l10n.directoryQuotaResetAt(_quotaResetAt!),
                          style: textTheme.labelSmall,
                        ),
                      ],
                    ],
                  ),
                )
              else if (items.isEmpty)
                EmptyState(message: l10n.directoryEmpty)
              else ...[
                for (final item in items) ...[
                  AppCard(
                    onPressed: widget.onOpenProfile == null
                        ? null
                        : () => widget.onOpenProfile!(item.modelUserId),
                    child: Row(
                      children: [
                        CircleAvatar(
                          backgroundColor: colors.surfaceMuted,
                          child: const ExcludeSemantics(
                            child: Icon(LucideIcons.user),
                          ),
                        ),
                        const SizedBox(width: BeautySpacing.space12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.displayName,
                                style: textTheme.titleMedium,
                              ),
                              if (item.workTypes.isNotEmpty)
                                Text(
                                  item.workTypes.join(' · '),
                                  style: textTheme.bodySmall?.copyWith(
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                              const SizedBox(height: BeautySpacing.space4),
                              Wrap(
                                spacing: BeautySpacing.space8,
                                runSpacing: BeautySpacing.space4,
                                children: [
                                  if (item.compensationType != null)
                                    _BadgePill(
                                      label: _compLabel(
                                        l10n,
                                        item.compensationType,
                                      ),
                                      accent: false,
                                    ),
                                  if (item.hasOpenCall)
                                    _BadgePill(
                                      label: l10n.directoryOpenCallBadge,
                                      accent: true,
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const ExcludeSemantics(
                          child: Icon(LucideIcons.chevronLeft),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: BeautySpacing.space12),
                ],
                if (_nextOffset != null && _nextOffset! <= 200)
                  AppButton(
                    label: l10n.exploreLoadMore,
                    variant: AppButtonVariant.outline,
                    loading: _loadingMore,
                    onPressed: () => _load(reset: false),
                  )
                else if (items.length >= 200)
                  Padding(
                    padding: const EdgeInsets.only(top: BeautySpacing.space8),
                    child: Text(
                      l10n.directoryCapReached,
                      textAlign: TextAlign.center,
                      style: textTheme.bodySmall,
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

class _BadgePill extends StatelessWidget {
  const _BadgePill({required this.label, required this.accent});

  final String label;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final colors = BeautyTokens.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: accent ? colors.successContainer : colors.surfaceMuted,
        borderRadius: BeautyRadii.pill,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: BeautySpacing.space8,
          vertical: BeautySpacing.space4,
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelSmall
              ?.copyWith(color: accent ? colors.success : colors.onSurface),
        ),
      ),
    );
  }
}
