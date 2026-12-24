import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/insights/data/insights_repository.dart';
import 'package:beauty/features/insights/domain/insights_models.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class BusinessInsightsScreen extends ConsumerStatefulWidget {
  const BusinessInsightsScreen({required this.brandId, this.onBack, super.key});

  final String brandId;
  final VoidCallback? onBack;

  @override
  ConsumerState<BusinessInsightsScreen> createState() =>
      _BusinessInsightsScreenState();
}

class _BusinessInsightsScreenState
    extends ConsumerState<BusinessInsightsScreen> {
  AsyncViewStatus _status = AsyncViewStatus.loading;
  BrandInsightsData? _data;
  bool _extended = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _status = AsyncViewStatus.loading);
    try {
      final d = await ref
          .read(insightsRepositoryProvider)
          .fetchInsights(widget.brandId, extended90Days: _extended);
      if (!mounted) return;
      setState(() {
        _data = d;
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
    return Scaffold(
      appBar: AppTopBar(
        title: l10n.insightsTitle,
        backLabel: widget.onBack == null ? null : l10n.designBack,
        onBack: widget.onBack,
      ),
      body: SafeArea(
        top: false,
        child: AsyncStateView<BrandInsightsData>(
          status: _status,
          data: _data,
          onRetry: _load,
          dataBuilder: (context, data) => ListView(
            padding: const EdgeInsets.all(BeautySpacing.gutter),
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.surfaceMuted,
                  borderRadius: BeautyRadii.md,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(BeautySpacing.space12),
                  child: Text(l10n.insightsNoGuaranteedEarnings),
                ),
              ),
              const SizedBox(height: BeautySpacing.space12),
              if (data.hasExtendedAccess) ...[
                SegmentedButton<bool>(
                  segments: [
                    ButtonSegment(value: false, label: Text(l10n.insights30d)),
                    ButtonSegment(value: true, label: Text(l10n.insights90d)),
                  ],
                  selected: {_extended},
                  onSelectionChanged: (v) {
                    setState(() => _extended = v.first);
                    _load();
                  },
                ),
                const SizedBox(height: BeautySpacing.space12),
              ],
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l10n.todayCountersTitle,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const SizedBox(height: BeautySpacing.space8),
                    Text(
                      '${l10n.todayOriginMarketplace}: ${data.marketplaceCount}',
                    ),
                    Text(
                      '${l10n.todayOriginShareLink}: ${data.brandLinkCount}',
                    ),
                    Text(
                      '${l10n.insightsExternalLabel}: ${data.manualExternalCount}',
                    ),
                  ],
                ),
              ),
              const SizedBox(height: BeautySpacing.space12),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('${l10n.insightsConfirmed}: ${data.confirmed}'),
                    Text('${l10n.insightsCompleted}: ${data.completed}'),
                    Text('${l10n.insightsCancelled}: ${data.cancelled}'),
                    Text('${l10n.insightsNoShow}: ${data.noShow}'),
                    Text('${l10n.insightsPending}: ${data.pendingRequests}'),
                    if (data.returningPct != null)
                      Text(
                        '${l10n.insightsReturningPct}: ${data.returningPct}%',
                      ),
                    if (data.occupancyPct != null)
                      Text(
                        '${l10n.insightsOccupancyPct}: ${data.occupancyPct}%',
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
