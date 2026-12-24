import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/app_toast.dart';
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

class BusinessModelProfileScreen extends ConsumerStatefulWidget {
  const BusinessModelProfileScreen({
    required this.brandId,
    required this.modelUserId,
    this.onCreateInviteOnlyCasting,
    this.onReportModel,
    this.onBlockModel,
    this.onBack,
    super.key,
  });

  final String brandId;
  final String modelUserId;
  final VoidCallback? onCreateInviteOnlyCasting;
  final VoidCallback? onReportModel;
  final VoidCallback? onBlockModel;
  final VoidCallback? onBack;

  @override
  ConsumerState<BusinessModelProfileScreen> createState() =>
      _BusinessModelProfileScreenState();
}

class _BusinessModelProfileScreenState
    extends ConsumerState<BusinessModelProfileScreen> {
  final _uuid = const Uuid();

  AsyncViewStatus _status = AsyncViewStatus.loading;
  DirectoryModelProfile? _profile;
  bool _isQuotaReached = false;
  String? _quotaResetAt;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _status = AsyncViewStatus.loading;
      _isQuotaReached = false;
    });
    try {
      final res = await ref
          .read(directoryRepositoryProvider)
          .fetchProfile(
            brandId: widget.brandId,
            modelUserId: widget.modelUserId,
            intentId: _uuid.v4(),
          );
      if (!mounted) return;
      if (res.isForbidden) {
        setState(() => _status = AsyncViewStatus.forbidden);
        return;
      }
      if (res.isNotFound) {
        setState(() => _status = AsyncViewStatus.notFound);
        return;
      }
      if (res.isQuotaReached) {
        setState(() {
          _isQuotaReached = true;
          _quotaResetAt = res.quotaResetAt;
          _status = AsyncViewStatus.data;
        });
        return;
      }
      setState(() {
        _profile = res.profile;
        _status = AsyncViewStatus.data;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _status = AsyncViewStatus.error);
    }
  }

  Future<void> _openInviteSheet() async {
    final l10n = AppLocalizations.of(context)!;
    final repo = ref.read(directoryRepositoryProvider);
    List<InviteCastingOption> castings = const [];
    try {
      castings = await repo.fetchInvitableCastings(widget.brandId);
    } catch (_) {
      castings = const [];
    }
    if (!mounted) return;
    final selectedCastingId = await showModalBottomSheet<String>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.all(BeautySpacing.gutter),
          children: [
            Text(
              l10n.directoryInviteCta,
              style: Theme.of(sheetContext).textTheme.titleLarge,
            ),
            const SizedBox(height: BeautySpacing.space12),
            if (castings.isEmpty)
              Text(l10n.directoryInviteNoCastings)
            else
              for (final c in castings)
                ListTile(
                  title: Text(c.title),
                  subtitle: Text(c.status),
                  onTap: () => Navigator.of(sheetContext).pop(c.id),
                ),
            if (widget.onCreateInviteOnlyCasting != null) ...[
              const SizedBox(height: BeautySpacing.space12),
              AppButton(
                label: l10n.directoryInviteCreateNewCta,
                variant: AppButtonVariant.outline,
                onPressed: () {
                  Navigator.of(sheetContext).pop();
                  widget.onCreateInviteOnlyCasting!();
                },
              ),
            ],
          ],
        ),
      ),
    );
    if (selectedCastingId == null || !mounted) return;
    final res = await repo.inviteToCasting(
      castingId: selectedCastingId,
      modelUserId: widget.modelUserId,
      intentId: _uuid.v4(),
    );
    if (!mounted) return;
    if (res.isSuccess) {
      AppToast.show(
        context,
        l10n.directoryInviteSentToast,
        tone: AppToastTone.success,
      );
    } else {
      AppToast.show(context, res.error!.messageKey, tone: AppToastTone.danger);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = BeautyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppTopBar(
        title: l10n.directoryProfileTitle,
        onBack: widget.onBack,
        actions: [
          if (widget.onReportModel != null)
            IconButton(
              tooltip: l10n.directoryReportCta,
              icon: const Icon(LucideIcons.flag),
              onPressed: widget.onReportModel,
            ),
          if (widget.onBlockModel != null)
            IconButton(
              tooltip: l10n.directoryBlockCta,
              icon: const Icon(LucideIcons.ban),
              onPressed: widget.onBlockModel,
            ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: _isQuotaReached
            ? Padding(
                padding: const EdgeInsets.all(BeautySpacing.gutter),
                child: AppCard(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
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
                ),
              )
            : AsyncStateView<DirectoryModelProfile>(
                status: _status,
                data: _profile,
                onRetry: _load,
                dataBuilder: (context, profile) => ListView(
                  padding: const EdgeInsets.all(BeautySpacing.gutter),
                  children: [
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              CircleAvatar(
                                radius: 28,
                                backgroundColor: colors.surfaceMuted,
                                backgroundImage: profile.profilePhotoUrl != null
                                    ? NetworkImage(profile.profilePhotoUrl!)
                                    : null,
                                child: profile.profilePhotoUrl == null
                                    ? const ExcludeSemantics(
                                        child: Icon(LucideIcons.user),
                                      )
                                    : null,
                              ),
                              const SizedBox(width: BeautySpacing.space12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      profile.displayName,
                                      style: textTheme.titleLarge,
                                    ),
                                    const SizedBox(
                                      height: BeautySpacing.space4,
                                    ),
                                    DecoratedBox(
                                      decoration: BoxDecoration(
                                        color: profile.isReadyToConfirm
                                            ? colors.successContainer
                                            : colors.warningContainer,
                                        borderRadius: BeautyRadii.pill,
                                      ),
                                      child: Padding(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: BeautySpacing.space8,
                                          vertical: BeautySpacing.space4,
                                        ),
                                        child: Text(
                                          profile.isReadyToConfirm
                                              ? l10n.directoryEligibleReady
                                              : l10n.directoryEligiblePending,
                                          style: textTheme.labelSmall?.copyWith(
                                            color: profile.isReadyToConfirm
                                                ? colors.success
                                                : colors.warning,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          if (profile.bio != null &&
                              profile.bio!.trim().isNotEmpty) ...[
                            const SizedBox(height: BeautySpacing.space12),
                            Text(profile.bio!, style: textTheme.bodyMedium),
                          ],
                          if (profile.workTypes.isNotEmpty) ...[
                            const SizedBox(height: BeautySpacing.space8),
                            Wrap(
                              spacing: BeautySpacing.space8,
                              runSpacing: BeautySpacing.space4,
                              children: [
                                for (final type in profile.workTypes)
                                  Chip(label: Text(type)),
                              ],
                            ),
                          ],
                          const SizedBox(height: BeautySpacing.space12),
                          AppButton(
                            label: l10n.directoryInviteCta,
                            onPressed: _openInviteSheet,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: BeautySpacing.space16),
                    AppCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            l10n.directoryRatingTitle,
                            style: textTheme.titleSmall,
                          ),
                          const SizedBox(height: BeautySpacing.space4),
                          Text(
                            profile.hasVerifiedAverage
                                ? l10n.directoryRatingValue(
                                    profile.ratingAverage!.toStringAsFixed(1),
                                    profile.ratingSampleSize,
                                  )
                                : l10n.exploreInsufficientRatings,
                            style: textTheme.bodyMedium,
                          ),
                        ],
                      ),
                    ),
                    if (profile.openCall != null) ...[
                      const SizedBox(height: BeautySpacing.space16),
                      AppCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.directoryOpenCallTitle,
                              style: textTheme.titleSmall,
                            ),
                            if (profile.openCall!.bio != null &&
                                profile.openCall!.bio!.trim().isNotEmpty) ...[
                              const SizedBox(height: BeautySpacing.space4),
                              Text(profile.openCall!.bio!),
                            ],
                            if (profile.openCall!.availabilityNote != null &&
                                profile.openCall!.availabilityNote!
                                    .trim()
                                    .isNotEmpty) ...[
                              const SizedBox(height: BeautySpacing.space4),
                              Text(
                                profile.openCall!.availabilityNote!,
                                style: textTheme.bodySmall,
                              ),
                            ],
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: BeautySpacing.space16),
                    Text(
                      l10n.directoryPortfolioTitle,
                      style: textTheme.titleMedium,
                    ),
                    const SizedBox(height: BeautySpacing.space8),
                    if (profile.portfolio.isEmpty)
                      EmptyState(message: l10n.directoryPortfolioEmpty)
                    else
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate:
                            const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              mainAxisSpacing: BeautySpacing.space8,
                              crossAxisSpacing: BeautySpacing.space8,
                              childAspectRatio: 0.85,
                            ),
                        itemCount: profile.portfolio.length,
                        itemBuilder: (context, index) {
                          final item = profile.portfolio[index];
                          return AppCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Expanded(
                                  child: item.thumbnailUrl != null
                                      ? ClipRRect(
                                          borderRadius: BeautyRadii.sm,
                                          child: Image.network(
                                            item.thumbnailUrl!,
                                            fit: BoxFit.cover,
                                          ),
                                        )
                                      : DecoratedBox(
                                          decoration: BoxDecoration(
                                            color: colors.surfaceMuted,
                                            borderRadius: BeautyRadii.sm,
                                          ),
                                          child: const Center(
                                            child: ExcludeSemantics(
                                              child: Icon(LucideIcons.image),
                                            ),
                                          ),
                                        ),
                                ),
                                if (item.caption != null &&
                                    item.caption!.trim().isNotEmpty) ...[
                                  const SizedBox(height: BeautySpacing.space4),
                                  Text(
                                    item.caption!,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: textTheme.labelSmall,
                                  ),
                                ],
                              ],
                            ),
                          );
                        },
                      ),
                  ],
                ),
              ),
      ),
    );
  }
}
