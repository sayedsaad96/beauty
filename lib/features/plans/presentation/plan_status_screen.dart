import 'package:beauty/core/flags/feature_flags.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/plans/data/plan_status_repository.dart';
import 'package:beauty/features/plans/domain/plan_status_models.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class PlanStatusScreen extends ConsumerStatefulWidget {
  const PlanStatusScreen({
    required this.brandId,
    this.onBack,
    this.clock,
    super.key,
  });

  final String brandId;
  final VoidCallback? onBack;
  final DateTime Function()? clock;

  @override
  ConsumerState<PlanStatusScreen> createState() => _PlanStatusScreenState();
}

class _PlanStatusScreenState extends ConsumerState<PlanStatusScreen> {
  AsyncViewStatus _status = AsyncViewStatus.loading;
  BrandEntitlementStatus? _entitlement;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _status = AsyncViewStatus.loading);
    try {
      final data = await ref
          .read(planStatusRepositoryProvider)
          .fetchEntitlement(widget.brandId);
      if (!mounted) return;
      setState(() {
        _entitlement = data;
        _status = AsyncViewStatus.data;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _status = AsyncViewStatus.error);
    }
  }

  String _sourceLabel(AppLocalizations l10n, BrandEntitlementStatus ent) =>
      switch (ent.source) {
        'PROMOTIONAL_GRANT' => l10n.planSourceGrant,
        'TRIAL' => l10n.planSourceTrial,
        'PAID' => l10n.planSourcePaid,
        _ => l10n.planSourceFree,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = BeautyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;
    // Advisory UI gate only; backend enforces PAID_SUBSCRIPTIONS strictly.
    final paidSubscriptionsEnabled = ref
        .watch(featureFlagsProvider)
        .value
        .isEnabled('PAID_SUBSCRIPTIONS');
    final now = (widget.clock ?? DateTime.now)();

    return Scaffold(
      appBar: AppTopBar(
        title: l10n.planStatusTitle,
        backLabel: widget.onBack == null ? null : l10n.designBack,
        onBack: widget.onBack,
      ),
      body: SafeArea(
        top: false,
        child: AsyncStateView<BrandEntitlementStatus>(
          status: _status,
          data: _entitlement,
          onRetry: _load,
          dataBuilder: (context, ent) {
            final remaining = ent.daysRemaining(now);
            return ListView(
              padding: const EdgeInsets.all(BeautySpacing.gutter),
              children: [
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        l10n.planCurrentSourceLabel,
                        style: textTheme.labelMedium?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: BeautySpacing.space4),
                      Text(
                        _sourceLabel(l10n, ent),
                        style: textTheme.titleLarge,
                      ),
                      if (ent.expiresAt != null && remaining != null) ...[
                        const SizedBox(height: BeautySpacing.space8),
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: colors.surfaceAccent,
                            borderRadius: BeautyRadii.md,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.all(BeautySpacing.space8),
                            child: Text(
                              l10n.planDaysRemaining(remaining),
                              style: textTheme.labelLarge,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (ent.hasExpiredGrant && ent.isFree) ...[
                  const SizedBox(height: BeautySpacing.space12),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.warningContainer,
                      borderRadius: BeautyRadii.md,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(BeautySpacing.space12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            l10n.planExpiredGrantTitle,
                            style: textTheme.titleSmall?.copyWith(
                              color: colors.warning,
                            ),
                          ),
                          const SizedBox(height: BeautySpacing.space4),
                          Text(
                            l10n.planExpiredGrantBody,
                            style: textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: BeautySpacing.space16),
                Text(l10n.planLimitsTitle, style: textTheme.titleLarge),
                const SizedBox(height: BeautySpacing.space8),
                AppCard(
                  child: Column(
                    children: [
                      _UsageRow(
                        label: l10n.planLimitPortfolio,
                        used: ent.portfolioUsed,
                        max: ent.portfolioMax,
                      ),
                      const Divider(),
                      _UsageRow(
                        label: l10n.planLimitBranches,
                        used: ent.branchesUsed,
                        max: ent.branchesMax,
                      ),
                      const Divider(),
                      _UsageRow(
                        label: l10n.planLimitManagers,
                        used: ent.managersUsed,
                        max: ent.managersMax,
                      ),
                      const Divider(),
                      _UsageRow(
                        label: l10n.planLimitCastings,
                        used: ent.castingsUsed,
                        max: ent.castingsMax,
                      ),
                      const Divider(),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: BeautySpacing.space8,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              l10n.planLimitInsights,
                              style: textTheme.bodyMedium,
                            ),
                            Text(
                              ent.isExtendedInsights
                                  ? l10n.planInsightsExtended
                                  : l10n.planInsightsBasic,
                              style: textTheme.labelLarge,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: BeautySpacing.space16),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        l10n.planPostExpiryTitle,
                        style: textTheme.titleSmall,
                      ),
                      const SizedBox(height: BeautySpacing.space4),
                      Text(
                        l10n.planPostExpiryBody,
                        style: textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                if (!paidSubscriptionsEnabled) ...[
                  const SizedBox(height: BeautySpacing.space12),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.surfaceMuted,
                      borderRadius: BeautyRadii.md,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(BeautySpacing.space12),
                      child: Text(
                        l10n.planSubscriptionsDisabledNote,
                        style: textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _UsageRow extends StatelessWidget {
  const _UsageRow({required this.label, required this.used, required this.max});

  final String label;
  final int used;
  final int max;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colors = BeautyTokens.of(context);
    final over = used >= max;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: BeautySpacing.space8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: textTheme.bodyMedium),
          Text(
            '$used / $max',
            style: textTheme.labelLarge?.copyWith(
              color: over ? colors.danger : colors.onSurface,
            ),
          ),
        ],
      ),
    );
  }
}
