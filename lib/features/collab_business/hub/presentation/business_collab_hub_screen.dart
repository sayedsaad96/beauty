import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/app_toast.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/collab_business/hub/data/collab_hub_repository.dart';
import 'package:beauty/features/collab_business/hub/domain/collab_hub_models.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

class BusinessCollabHubScreen extends ConsumerStatefulWidget {
  const BusinessCollabHubScreen({
    required this.brandId,
    this.onOpenCastings,
    this.onOpenDirectory,
    this.onOpenApplications,
    this.onOpenSessions,
    this.onOpenAppeal,
    this.onBack,
    super.key,
  });

  final String brandId;
  final VoidCallback? onOpenCastings;
  final VoidCallback? onOpenDirectory;
  final VoidCallback? onOpenApplications;
  final VoidCallback? onOpenSessions;
  final VoidCallback? onOpenAppeal;
  final VoidCallback? onBack;

  @override
  ConsumerState<BusinessCollabHubScreen> createState() =>
      _BusinessCollabHubScreenState();
}

class _BusinessCollabHubScreenState
    extends ConsumerState<BusinessCollabHubScreen> {
  AsyncViewStatus _status = AsyncViewStatus.loading;
  CollabHubData? _data;
  bool _submitting = false;
  late String _requestIntentId = const Uuid().v4();

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _status = AsyncViewStatus.loading);
    try {
      final data = await ref
          .read(collabHubRepositoryProvider)
          .fetchHub(widget.brandId);
      if (!mounted) return;
      setState(() {
        _data = data;
        _status = data.hasCollabAccess
            ? AsyncViewStatus.data
            : AsyncViewStatus.forbidden;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _status = AsyncViewStatus.error);
    }
  }

  Future<void> _requestAccess(CollabHubData data) async {
    if (_submitting) return;
    setState(() => _submitting = true);
    final res = await ref
        .read(collabHubRepositoryProvider)
        .requestProfessionalAccess(
          brandId: data.brandId,
          expectedVersion: data.brandVersion,
          intentId: _requestIntentId,
        );
    if (!mounted) return;
    setState(() => _submitting = false);
    final l10n = AppLocalizations.of(context)!;
    if (res.isSuccess) {
      _requestIntentId = const Uuid().v4();
      AppToast.show(
        context,
        l10n.collabHubRequestSentToast,
        tone: AppToastTone.success,
      );
      await _load();
    } else {
      AppToast.show(context, res.error!.messageKey, tone: AppToastTone.danger);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppTopBar(title: l10n.collabHubTitle, onBack: widget.onBack),
      body: SafeArea(
        top: false,
        child: AsyncStateView<CollabHubData>(
          status: _status,
          data: _data,
          onRetry: _load,
          dataBuilder: (context, data) => data.isTrustActive
              ? _ActiveCollabHub(
                  data: data,
                  onOpenCastings: widget.onOpenCastings,
                  onOpenDirectory: widget.onOpenDirectory,
                  onOpenApplications: widget.onOpenApplications,
                  onOpenSessions: widget.onOpenSessions,
                  onRefresh: _load,
                )
              : _TrustGateView(
                  data: data,
                  submitting: _submitting,
                  onRequestAccess: () => _requestAccess(data),
                  onOpenAppeal: widget.onOpenAppeal,
                  onRefresh: _load,
                ),
        ),
      ),
    );
  }
}

class _TrustGateView extends StatelessWidget {
  const _TrustGateView({
    required this.data,
    required this.submitting,
    required this.onRequestAccess,
    required this.onOpenAppeal,
    required this.onRefresh,
  });

  final CollabHubData data;
  final bool submitting;
  final VoidCallback onRequestAccess;
  final VoidCallback? onOpenAppeal;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = BeautyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;

    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        padding: const EdgeInsets.all(BeautySpacing.gutter),
        children: [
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
                    l10n.collabHubTrustGateTitle,
                    style: textTheme.headlineSmall?.copyWith(
                      color: colors.champagne,
                    ),
                  ),
                  const SizedBox(height: BeautySpacing.space8),
                  Text(
                    l10n.collabHubPublishNotTrust,
                    style: textTheme.bodyMedium?.copyWith(
                      color: colors.champagne,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: BeautySpacing.space16),
          if (data.isPendingReview)
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.collabHubPendingReviewTitle,
                    style: textTheme.titleMedium,
                  ),
                  const SizedBox(height: BeautySpacing.space4),
                  Text(
                    l10n.collabHubPendingReviewBody,
                    style: textTheme.bodySmall,
                  ),
                ],
              ),
            )
          else if (data.isRestricted)
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    l10n.collabHubRestrictedTitle,
                    style: textTheme.titleMedium?.copyWith(
                      color: colors.danger,
                    ),
                  ),
                  const SizedBox(height: BeautySpacing.space4),
                  Text(
                    l10n.collabHubRestrictedBody,
                    style: textTheme.bodySmall,
                  ),
                  if (onOpenAppeal != null) ...[
                    const SizedBox(height: BeautySpacing.space12),
                    AppButton(
                      label: l10n.collabHubAppealCta,
                      variant: AppButtonVariant.outline,
                      onPressed: onOpenAppeal,
                    ),
                  ],
                ],
              ),
            ),
          const SizedBox(height: BeautySpacing.space16),
          Text(l10n.collabHubChecklistTitle, style: textTheme.titleMedium),
          const SizedBox(height: BeautySpacing.space8),
          if (data.checks.isEmpty)
            EmptyState(message: l10n.collabHubNoChecksYet)
          else
            for (final item in data.checks) ...[
              AppCard(
                child: Row(
                  children: [
                    Icon(
                      item.passed
                          ? LucideIcons.circleCheck
                          : LucideIcons.circleAlert,
                      color: item.passed ? colors.success : colors.warning,
                    ),
                    const SizedBox(width: BeautySpacing.space12),
                    Expanded(
                      child: Text(item.labelAr, style: textTheme.bodyMedium),
                    ),
                    Text(
                      item.passed
                          ? l10n.collabHubChecklistPass
                          : l10n.collabHubChecklistFail,
                      style: textTheme.labelSmall?.copyWith(
                        color: item.passed ? colors.success : colors.warning,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: BeautySpacing.space8),
            ],
          if (data.canRequestAccess) ...[
            const SizedBox(height: BeautySpacing.space16),
            AppButton(
              label: l10n.collabHubRequestAccessCta,
              loading: submitting,
              onPressed: onRequestAccess,
            ),
          ],
        ],
      ),
    );
  }
}

class _ActiveCollabHub extends StatelessWidget {
  const _ActiveCollabHub({
    required this.data,
    required this.onOpenCastings,
    required this.onOpenDirectory,
    required this.onOpenApplications,
    required this.onOpenSessions,
    required this.onRefresh,
  });

  final CollabHubData data;
  final VoidCallback? onOpenCastings;
  final VoidCallback? onOpenDirectory;
  final VoidCallback? onOpenApplications;
  final VoidCallback? onOpenSessions;
  final Future<void> Function() onRefresh;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return RefreshIndicator(
      onRefresh: onRefresh,
      child: ListView(
        padding: const EdgeInsets.all(BeautySpacing.gutter),
        children: [
          if (data.canWriteCastings || data.canSign)
            _HubSectionCard(
              icon: LucideIcons.megaphone,
              title: l10n.collabHubSectionCastings,
              count: data.castingsCount,
              onPressed: onOpenCastings,
            ),
          if (data.canViewDirectory)
            _HubSectionCard(
              icon: LucideIcons.users,
              title: l10n.collabHubSectionDirectory,
              onPressed: onOpenDirectory,
            ),
          if (data.canWriteCastings || data.canSign)
            _HubSectionCard(
              icon: LucideIcons.inbox,
              title: l10n.collabHubSectionApplications,
              count: data.applicationsCount,
              onPressed: onOpenApplications,
            ),
          if (data.canWriteCastings || data.canSign)
            _HubSectionCard(
              icon: LucideIcons.calendarCheck2,
              title: l10n.collabHubSectionSessions,
              count: data.sessionsCount,
              onPressed: onOpenSessions,
            ),
        ],
      ),
    );
  }
}

class _HubSectionCard extends StatelessWidget {
  const _HubSectionCard({
    required this.icon,
    required this.title,
    this.count,
    this.onPressed,
  });

  final IconData icon;
  final String title;
  final int? count;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final colors = BeautyTokens.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: BeautySpacing.space12),
      child: AppCard(
        onPressed: onPressed,
        child: Row(
          children: [
            ExcludeSemantics(child: Icon(icon, color: colors.plumDeep)),
            const SizedBox(width: BeautySpacing.space12),
            Expanded(child: Text(title, style: textTheme.titleMedium)),
            if (count != null) ...[
              DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.surfaceMuted,
                  borderRadius: BeautyRadii.pill,
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: BeautySpacing.space12,
                    vertical: BeautySpacing.space4,
                  ),
                  child: Text('$count', style: textTheme.labelMedium),
                ),
              ),
              const SizedBox(width: BeautySpacing.space8),
            ],
            const ExcludeSemantics(child: Icon(LucideIcons.chevronLeft)),
          ],
        ),
      ),
    );
  }
}
