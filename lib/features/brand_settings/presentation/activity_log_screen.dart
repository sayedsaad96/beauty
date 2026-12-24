import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/brand_settings/data/brand_activity_repository.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class BrandActivityLogScreen extends ConsumerStatefulWidget {
  const BrandActivityLogScreen({required this.brandId, this.onBack, super.key});

  final String brandId;
  final VoidCallback? onBack;

  @override
  ConsumerState<BrandActivityLogScreen> createState() =>
      _BrandActivityLogScreenState();
}

class _BrandActivityLogScreenState
    extends ConsumerState<BrandActivityLogScreen> {
  AsyncViewStatus _status = AsyncViewStatus.loading;
  BrandActivityData? _data;
  String _actionFilter = 'ALL';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _status = AsyncViewStatus.loading);
    try {
      final data = await ref
          .read(brandActivityRepositoryProvider)
          .fetchActivity(widget.brandId);
      if (!mounted) return;
      if (!data.isOwner) {
        setState(() {
          _data = data;
          _status = AsyncViewStatus.forbidden;
        });
        return;
      }
      setState(() {
        _data = data;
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
    return Scaffold(
      appBar: AppTopBar(
        title: l10n.activityLogTitle,
        backLabel: widget.onBack == null ? null : l10n.designBack,
        onBack: widget.onBack,
      ),
      body: SafeArea(
        top: false,
        child: AsyncStateView<BrandActivityData>(
          status: _status,
          data: _data,
          onRetry: _load,
          dataBuilder: (context, data) {
            final filtered = _actionFilter == 'ALL'
                ? data.entries
                : data.entries
                      .where((e) => e.actionCode == _actionFilter)
                      .toList();
            final codes = data.entries
                .map((e) => e.actionCode)
                .toSet()
                .toList();
            return ListView(
              padding: const EdgeInsets.all(BeautySpacing.gutter),
              children: [
                if (codes.isNotEmpty) ...[
                  Wrap(
                    spacing: BeautySpacing.space8,
                    children: [
                      ChoiceChip(
                        label: Text(l10n.portfolioFilterAll),
                        selected: _actionFilter == 'ALL',
                        onSelected: (_) =>
                            setState(() => _actionFilter = 'ALL'),
                      ),
                      for (final code in codes)
                        ChoiceChip(
                          label: Text(code),
                          selected: _actionFilter == code,
                          onSelected: (_) =>
                              setState(() => _actionFilter = code),
                        ),
                    ],
                  ),
                  const SizedBox(height: BeautySpacing.space12),
                ],
                if (filtered.isEmpty)
                  EmptyState(message: l10n.activityLogEmpty)
                else
                  for (final e in filtered) ...[
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            e.actionCode,
                            style: Theme.of(context).textTheme.titleSmall,
                          ),
                          Text(
                            '${e.actorName ?? l10n.teamRoleOwner} · ${e.targetType}',
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: BeautySpacing.space8),
                  ],
              ],
            );
          },
        ),
      ),
    );
  }
}
