import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/brand_settings/data/brand_settings_repository.dart';
import 'package:beauty/features/brand_settings/domain/brand_settings_models.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

class BusinessMoreHubScreen extends ConsumerStatefulWidget {
  const BusinessMoreHubScreen({
    required this.brandId,
    this.onOpenSettings,
    this.onOpenCatalog,
    this.onOpenBranches,
    this.onOpenResources,
    this.onOpenTeam,
    this.onOpenPortfolio,
    this.onOpenPlan,
    this.onOpenShareLink,
    this.onOpenBookings,
    this.onOpenCrm,
    this.onOpenReviews,
    this.onOpenInsights,
    this.onOpenActivity,
    this.onOpenAccount,
    this.onOpenTrust,
    super.key,
  });

  final String brandId;
  final VoidCallback? onOpenSettings;
  final VoidCallback? onOpenCatalog;
  final VoidCallback? onOpenBranches;
  final VoidCallback? onOpenResources;
  final VoidCallback? onOpenTeam;
  final VoidCallback? onOpenPortfolio;
  final VoidCallback? onOpenPlan;
  final VoidCallback? onOpenShareLink;
  final VoidCallback? onOpenBookings;
  final VoidCallback? onOpenCrm;
  final VoidCallback? onOpenReviews;
  final VoidCallback? onOpenInsights;
  final VoidCallback? onOpenActivity;
  final VoidCallback? onOpenAccount;
  final VoidCallback? onOpenTrust;

  @override
  ConsumerState<BusinessMoreHubScreen> createState() =>
      _BusinessMoreHubScreenState();
}

class _BusinessMoreHubScreenState extends ConsumerState<BusinessMoreHubScreen> {
  AsyncViewStatus _status = AsyncViewStatus.loading;
  BrandSettingsModel? _model;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _status = AsyncViewStatus.loading);
    try {
      final data = await ref
          .read(brandSettingsRepositoryProvider)
          .fetchSettings(widget.brandId);
      if (!mounted) return;
      setState(() {
        _model = data;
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
      appBar: AppTopBar(title: l10n.businessMoreTitle),
      body: SafeArea(
        top: false,
        child: AsyncStateView<BrandSettingsModel>(
          status: _status,
          data: _model,
          onRetry: _load,
          dataBuilder: (context, model) => ListView(
            padding: const EdgeInsets.all(BeautySpacing.gutter),
            children: [
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      model.name,
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: BeautySpacing.space8),
                    Wrap(
                      spacing: BeautySpacing.space8,
                      runSpacing: BeautySpacing.space4,
                      children: [
                        _MiniBadge(
                          label: model.brandStatus,
                          positive: model.isPublished,
                        ),
                        _MiniBadge(
                          label:
                              '${l10n.businessMoreTrustCard}: ${model.trustStatus}',
                          positive: model.trustStatus == 'ACTIVE',
                        ),
                      ],
                    ),
                    if (widget.onOpenTrust != null) ...[
                      const SizedBox(height: BeautySpacing.space12),
                      AppButton(
                        label: l10n.businessMoreTrustRequest,
                        variant: AppButtonVariant.outline,
                        onPressed: widget.onOpenTrust,
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: BeautySpacing.space16),
              if (model.canManageSettings && widget.onOpenSettings != null)
                _HubTile(
                  icon: LucideIcons.settings,
                  label: l10n.businessMoreSettings,
                  onTap: widget.onOpenSettings!,
                ),
              if (model.canManageServices && widget.onOpenCatalog != null)
                _HubTile(
                  icon: LucideIcons.sparkles,
                  label: l10n.businessMoreCatalog,
                  onTap: widget.onOpenCatalog!,
                ),
              if (widget.onOpenBranches != null)
                _HubTile(
                  icon: LucideIcons.mapPin,
                  label: l10n.businessMoreBranches,
                  onTap: widget.onOpenBranches!,
                ),
              if (model.canManageResources && widget.onOpenResources != null)
                _HubTile(
                  icon: LucideIcons.calendarOff,
                  label: l10n.businessMoreResources,
                  onTap: widget.onOpenResources!,
                ),
              if (model.canManageMedia && widget.onOpenPortfolio != null)
                _HubTile(
                  icon: LucideIcons.images,
                  label: l10n.businessMorePortfolio,
                  onTap: widget.onOpenPortfolio!,
                ),
              if (model.canManageTeam && widget.onOpenTeam != null)
                _HubTile(
                  icon: LucideIcons.users,
                  label: l10n.businessMoreTeam,
                  onTap: widget.onOpenTeam!,
                ),
              if (widget.onOpenBookings != null)
                _HubTile(
                  icon: LucideIcons.calendarCheck,
                  label: l10n.businessMoreBookings,
                  onTap: widget.onOpenBookings!,
                ),
              if (widget.onOpenCrm != null)
                _HubTile(
                  icon: LucideIcons.contact,
                  label: l10n.businessMoreCrm,
                  onTap: widget.onOpenCrm!,
                ),
              if (widget.onOpenReviews != null)
                _HubTile(
                  icon: LucideIcons.star,
                  label: l10n.businessMoreReviews,
                  onTap: widget.onOpenReviews!,
                ),
              if (widget.onOpenInsights != null)
                _HubTile(
                  icon: LucideIcons.chartColumn,
                  label: l10n.businessMoreInsights,
                  onTap: widget.onOpenInsights!,
                ),
              if (model.canManageTeam && widget.onOpenActivity != null)
                _HubTile(
                  icon: LucideIcons.history,
                  label: l10n.businessMoreActivity,
                  onTap: widget.onOpenActivity!,
                ),
              if (widget.onOpenShareLink != null)
                _HubTile(
                  icon: LucideIcons.share2,
                  label: l10n.businessMoreShareLink,
                  onTap: widget.onOpenShareLink!,
                ),
              if (widget.onOpenPlan != null)
                _HubTile(
                  icon: LucideIcons.award,
                  label: l10n.businessMorePlan,
                  onTap: widget.onOpenPlan!,
                ),
              if (widget.onOpenAccount != null)
                _HubTile(
                  icon: LucideIcons.user,
                  label: l10n.businessMoreAccount,
                  onTap: widget.onOpenAccount!,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MiniBadge extends StatelessWidget {
  const _MiniBadge({required this.label, required this.positive});

  final String label;
  final bool positive;

  @override
  Widget build(BuildContext context) {
    final colors = BeautyTokens.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: positive ? colors.successContainer : colors.surfaceMuted,
        borderRadius: BeautyRadii.pill,
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: BeautySpacing.space12,
          vertical: BeautySpacing.space4,
        ),
        child: Text(
          label,
          style: Theme.of(context).textTheme.labelSmall
              ?.copyWith(color: positive ? colors.success : colors.onSurface),
        ),
      ),
    );
  }
}

class _HubTile extends StatelessWidget {
  const _HubTile({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    minVerticalPadding: BeautySpacing.space12,
    leading: ExcludeSemantics(child: Icon(icon)),
    title: Text(label),
    trailing: const ExcludeSemantics(child: Icon(LucideIcons.chevronLeft)),
    onTap: onTap,
  );
}
