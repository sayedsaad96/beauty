import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/business_dashboard/data/today_repository.dart';
import 'package:beauty/features/business_dashboard/domain/today_models.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

class TodayDashboardScreen extends ConsumerStatefulWidget {
  const TodayDashboardScreen({
    required this.brandId,
    this.onAddManualBooking,
    this.onBlockTime,
    this.onShareBrandLink,
    this.onOpenBooking,
    this.onOpenPlan,
    super.key,
  });

  final String brandId;
  final VoidCallback? onAddManualBooking;
  final VoidCallback? onBlockTime;
  final VoidCallback? onShareBrandLink;
  final ValueChanged<String>? onOpenBooking;
  final VoidCallback? onOpenPlan;

  @override
  ConsumerState<TodayDashboardScreen> createState() =>
      _TodayDashboardScreenState();
}

class _TodayDashboardScreenState extends ConsumerState<TodayDashboardScreen> {
  AsyncViewStatus _status = AsyncViewStatus.loading;
  TodayDashboardData? _data;
  String? _selectedBranchId;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({String? branchId}) async {
    setState(() => _status = AsyncViewStatus.loading);
    try {
      final data = await ref
          .read(todayDashboardRepositoryProvider)
          .fetchToday(widget.brandId, branchId: branchId);
      if (!mounted) return;
      setState(() {
        _data = data;
        _selectedBranchId = branchId;
        _status = AsyncViewStatus.data;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _status = AsyncViewStatus.error);
    }
  }

  String _actionKindLabel(AppLocalizations l10n, String kind) => switch (kind) {
    'APPROVAL' => l10n.todayActionApproval,
    'HOLD_EXPIRING' => l10n.todayActionHoldExpiring,
    _ => l10n.todayActionDeposit,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = BeautyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: Text(l10n.todayTitle)),
      body: SafeArea(
        top: false,
        child: AsyncStateView<TodayDashboardData>(
          status: _status,
          data: _data,
          onRetry: () => _load(branchId: _selectedBranchId),
          dataBuilder: (context, data) => RefreshIndicator(
            onRefresh: () => _load(branchId: _selectedBranchId),
            child: ListView(
              padding: const EdgeInsets.all(BeautySpacing.gutter),
              children: [
                if (data.branches.length > 1) ...[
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
                            label: Text(l10n.todayAllBranches),
                            selected: _selectedBranchId == null,
                            onSelected: (_) => _load(),
                          ),
                        ),
                        for (final branch in data.branches)
                          Padding(
                            padding: const EdgeInsetsDirectional.only(
                              end: BeautySpacing.space8,
                            ),
                            child: ChoiceChip(
                              label: Text(branch.name),
                              selected: _selectedBranchId == branch.id,
                              onSelected: (_) => _load(branchId: branch.id),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: BeautySpacing.space12),
                ],
                if (data.hasExpiringGrant) ...[
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.warningContainer,
                      borderRadius: BeautyRadii.md,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(BeautySpacing.space12),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              l10n.todayGrantExpiringBanner,
                              style: textTheme.bodySmall?.copyWith(
                                color: colors.warning,
                              ),
                            ),
                          ),
                          if (widget.onOpenPlan != null)
                            TextButton(
                              onPressed: widget.onOpenPlan,
                              child: Text(l10n.businessMorePlan),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: BeautySpacing.space12),
                ],
                DecoratedBox(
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
                          l10n.todayTitle,
                          style: textTheme.labelLarge?.copyWith(
                            color: colors.champagne,
                          ),
                        ),
                        const SizedBox(height: BeautySpacing.space4),
                        Text(
                          l10n.todayBookingsHeroCount(data.todayBookingCount),
                          style: textTheme.headlineMedium?.copyWith(
                            color: colors.champagne,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: BeautySpacing.space16),
                Wrap(
                  spacing: BeautySpacing.space8,
                  runSpacing: BeautySpacing.space8,
                  children: [
                    AppButton(
                      label: l10n.todayQuickManualBooking,
                      onPressed: widget.onAddManualBooking,
                    ),
                    AppButton(
                      label: l10n.todayQuickBlockTime,
                      variant: AppButtonVariant.outline,
                      onPressed: widget.onBlockTime,
                    ),
                    AppButton(
                      label: l10n.todayQuickShareLink,
                      variant: AppButtonVariant.outline,
                      onPressed: widget.onShareBrandLink,
                    ),
                  ],
                ),
                const SizedBox(height: BeautySpacing.space20),
                Text(l10n.todayCountersTitle, style: textTheme.titleLarge),
                const SizedBox(height: BeautySpacing.space8),
                Row(
                  children: [
                    Expanded(
                      child: _CounterTile(
                        label: l10n.todayOriginMarketplace,
                        count: data.originCounts.marketplace,
                      ),
                    ),
                    const SizedBox(width: BeautySpacing.space8),
                    Expanded(
                      child: _CounterTile(
                        label: l10n.todayOriginShareLink,
                        count: data.originCounts.brandShareLink,
                      ),
                    ),
                    const SizedBox(width: BeautySpacing.space8),
                    Expanded(
                      child: _CounterTile(
                        label: l10n.todayOriginManual,
                        count: data.originCounts.manualExternal,
                      ),
                    ),
                  ],
                ),
                if (data.collabCounts.hasAny) ...[
                  const SizedBox(height: BeautySpacing.space20),
                  Text(
                    l10n.todayCollabSummaryTitle,
                    style: textTheme.titleLarge,
                  ),
                  const SizedBox(height: BeautySpacing.space8),
                  Row(
                    children: [
                      Expanded(
                        child: _CounterTile(
                          label: l10n.todayCollabPendingApps,
                          count: data.collabCounts.pendingApplications,
                        ),
                      ),
                      const SizedBox(width: BeautySpacing.space8),
                      Expanded(
                        child: _CounterTile(
                          label: l10n.todayCollabAwaitingSign,
                          count: data.collabCounts.awaitingBrandSignature,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: BeautySpacing.space8),
                  Row(
                    children: [
                      Expanded(
                        child: _CounterTile(
                          label: l10n.todayCollabDeliverablesDue,
                          count: data.collabCounts.deliverablesDue,
                        ),
                      ),
                      const SizedBox(width: BeautySpacing.space8),
                      Expanded(
                        child: _CounterTile(
                          label: l10n.todayCollabUpcomingSessions,
                          count: data.collabCounts.upcomingSessions,
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: BeautySpacing.space20),
                Text(l10n.todayNeedsActionTitle, style: textTheme.titleLarge),
                const SizedBox(height: BeautySpacing.space8),
                if (data.pendingActions.isEmpty)
                  EmptyState(message: l10n.todayNoActionsEmpty)
                else
                  for (final item in data.pendingActions) ...[
                    AppCard(
                      onPressed: widget.onOpenBooking == null
                          ? null
                          : () => widget.onOpenBooking!(item.bookingId),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(item.code, style: textTheme.titleSmall),
                                Text(
                                  _actionKindLabel(l10n, item.kind),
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

class _CounterTile extends StatelessWidget {
  const _CounterTile({required this.label, required this.count});

  final String label;
  final int count;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return AppCard(
      child: Column(
        children: [
          Text('$count', style: textTheme.titleLarge),
          const SizedBox(height: BeautySpacing.space4),
          Text(label, textAlign: TextAlign.center, style: textTheme.labelSmall),
        ],
      ),
    );
  }
}
