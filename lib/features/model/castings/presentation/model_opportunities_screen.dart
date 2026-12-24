import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/model/castings/data/model_castings_repository.dart';
import 'package:beauty/features/model/castings/domain/model_casting_models.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

class ModelOpportunitiesScreen extends ConsumerStatefulWidget {
  const ModelOpportunitiesScreen({this.onOpenCasting, super.key});

  final ValueChanged<String>? onOpenCasting;

  @override
  ConsumerState<ModelOpportunitiesScreen> createState() =>
      _ModelOpportunitiesScreenState();
}

class _ModelOpportunitiesScreenState
    extends ConsumerState<ModelOpportunitiesScreen> {
  AsyncViewStatus _status = AsyncViewStatus.loading;
  List<ModelCastingItem> _items = const [];
  String? _compFilter;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _status = AsyncViewStatus.loading);
    try {
      final list = await ref
          .read(modelCastingsRepositoryProvider)
          .fetchOpportunities(compensationType: _compFilter);
      if (!mounted) return;
      setState(() {
        _items = list;
        _status = AsyncViewStatus.data;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _status = AsyncViewStatus.error);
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
      appBar: AppTopBar(title: l10n.modelOppsTitle),
      body: SafeArea(
        top: false,
        child: AsyncStateView<List<ModelCastingItem>>(
          status: _status,
          data: _items,
          onRetry: _load,
          dataBuilder: (context, items) => RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              padding: const EdgeInsets.all(BeautySpacing.gutter),
              children: [
                Wrap(
                  spacing: BeautySpacing.space8,
                  children: [
                    for (final c in const [null, 'PAID', 'TFP', 'NEGOTIABLE'])
                      ChoiceChip(
                        label: Text(_compLabel(l10n, c)),
                        selected: _compFilter == c,
                        onSelected: (_) {
                          _compFilter = c;
                          _load();
                        },
                      ),
                  ],
                ),
                const SizedBox(height: BeautySpacing.space12),
                Text(
                  l10n.modelOppsFreeApplyNote,
                  style: textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: BeautySpacing.space12),
                if (items.isEmpty)
                  EmptyState(message: l10n.modelOppsEmpty)
                else
                  for (final item in items) ...[
                    AppCard(
                      onPressed: widget.onOpenCasting == null
                          ? null
                          : () => widget.onOpenCasting!(item.id),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  item.title,
                                  style: textTheme.titleMedium,
                                ),
                              ),
                              const ExcludeSemantics(
                                child: Icon(LucideIcons.chevronLeft),
                              ),
                            ],
                          ),
                          const SizedBox(height: BeautySpacing.space4),
                          Text(item.workType, style: textTheme.bodySmall),
                          const SizedBox(height: BeautySpacing.space8),
                          Wrap(
                            spacing: BeautySpacing.space8,
                            runSpacing: BeautySpacing.space4,
                            children: [
                              _TagPill(
                                label: _compLabel(l10n, item.compensationType),
                                tone: colors.surfaceMuted,
                              ),
                              _TagPill(
                                label: item.isFilled
                                    ? l10n.castingsFilledBadge
                                    : l10n.modelOppsSlotsLeft(item.slotsLeft),
                                tone: item.isFilled
                                    ? colors.warningContainer
                                    : colors.successContainer,
                              ),
                              if (item.alreadyApplied)
                                _TagPill(
                                  label: l10n.modelOppsAlreadyApplied,
                                  tone: colors.surfaceAccent,
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: BeautySpacing.space12),
                  ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TagPill extends StatelessWidget {
  const _TagPill({required this.label, required this.tone});

  final String label;
  final Color tone;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(color: tone, borderRadius: BeautyRadii.pill),
    child: Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: BeautySpacing.space8,
        vertical: BeautySpacing.space4,
      ),
      child: Text(label, style: Theme.of(context).textTheme.labelSmall),
    ),
  );
}
