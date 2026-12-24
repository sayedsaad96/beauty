import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/app_toast.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/collab_shared/agreement/domain/agreement_models.dart';
import 'package:beauty/features/collab_shared/terms_editor/domain/terms_models.dart';
import 'package:beauty/features/collab_shared/terms_editor/presentation/terms_editor_sheet.dart';
import 'package:beauty/features/model/applications/data/model_applications_repository.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

class ModelApplicationsScreen extends ConsumerStatefulWidget {
  const ModelApplicationsScreen({this.onOpenAgreement, super.key});

  final ValueChanged<String>? onOpenAgreement;

  @override
  ConsumerState<ModelApplicationsScreen> createState() =>
      _ModelApplicationsScreenState();
}

class _ModelApplicationsScreenState
    extends ConsumerState<ModelApplicationsScreen> {
  final _uuid = const Uuid();
  AsyncViewStatus _status = AsyncViewStatus.loading;
  List<ModelApplicationItem> _items = const [];
  final Set<String> _staleChangedIds = {};
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _status = AsyncViewStatus.loading);
    try {
      final list = await ref
          .read(modelApplicationsRepositoryProvider)
          .fetchMyApplications();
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

  Future<void> _respond(ModelApplicationItem item, String action) async {
    if (_busy) return;
    setState(() => _busy = true);
    final res = await ref
        .read(modelApplicationsRepositoryProvider)
        .respond(
          applicationId: item.id,
          expectedVersion: item.version,
          action: action,
          intentId: _uuid.v4(),
        );
    if (!mounted) return;
    setState(() => _busy = false);
    final l10n = AppLocalizations.of(context)!;
    if (res.isSuccess) {
      AppToast.show(
        context,
        l10n.applicationsUpdatedToast,
        tone: AppToastTone.success,
      );
      await _load();
    } else {
      AppToast.show(context, res.error!.messageKey, tone: AppToastTone.danger);
    }
  }

  Future<void> _approve(ModelApplicationItem item) async {
    if (_busy || item.agreementId == null || item.activeVersionId == null) {
      return;
    }
    setState(() => _busy = true);
    final res = await ref
        .read(modelApplicationsRepositoryProvider)
        .approveOffer(
          agreementId: item.agreementId!,
          expectedVersion: item.agreementVersion,
          agreementVersionId: item.activeVersionId!,
          intentId: _uuid.v4(),
        );
    if (!mounted) return;
    setState(() => _busy = false);
    final l10n = AppLocalizations.of(context)!;
    if (res.isSuccess) {
      _staleChangedIds.remove(item.id);
      AppToast.show(
        context,
        l10n.agreementActionDoneToast,
        tone: AppToastTone.success,
      );
      await _load();
    } else {
      final err = res.error!;
      if (err.code == 'TERMS_VERSION_CHANGED' ||
          err.code == 'VERSION_CONFLICT') {
        setState(() => _staleChangedIds.add(item.id));
        AppToast.show(
          context,
          l10n.modelAppsTermsChanged,
          tone: AppToastTone.warning,
        );
        await _load();
      } else {
        AppToast.show(context, err.messageKey, tone: AppToastTone.danger);
      }
    }
  }

  Future<void> _counter(ModelApplicationItem item) async {
    if (_busy || item.agreementId == null) return;
    final initial =
        item.terms ??
        CollaborationTermsDraft(
          startsAt: DateTime.now().toUtc().add(const Duration(days: 3)),
          endsAt: DateTime.now().toUtc().add(const Duration(days: 3, hours: 3)),
          venueType: 'STUDIO',
          venueName: 'Studio',
          venueAddressText: 'Address',
          compensationType: 'TFP',
        );
    final updated = await showModalBottomSheet<CollaborationTermsDraft>(
      context: context,
      isScrollControlled: true,
      builder: (_) => TermsEditorSheet(
        initialTerms: initial,
        versionNo: item.agreementVersion,
        counterpartySigned: true,
      ),
    );
    if (updated == null || !mounted) return;
    setState(() => _busy = true);
    final res = await ref
        .read(modelApplicationsRepositoryProvider)
        .counterOffer(
          agreementId: item.agreementId!,
          expectedVersion: item.agreementVersion,
          terms: updated,
          intentId: _uuid.v4(),
        );
    if (!mounted) return;
    setState(() => _busy = false);
    final l10n = AppLocalizations.of(context)!;
    if (res.isSuccess) {
      AppToast.show(
        context,
        l10n.applicationsOfferSentToast,
        tone: AppToastTone.success,
      );
      await _load();
    } else {
      AppToast.show(context, res.error!.messageKey, tone: AppToastTone.danger);
    }
  }

  Widget _buildList(
    BuildContext context,
    List<ModelApplicationItem> items, {
    required bool isInviteTab,
  }) {
    final l10n = AppLocalizations.of(context)!;
    final colors = BeautyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;
    if (items.isEmpty) {
      return Center(child: EmptyState(message: l10n.modelAppsEmpty));
    }
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.all(BeautySpacing.gutter),
        children: [
          for (final item in items) ...[
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          isInviteTab
                              ? l10n.modelAppsTabInvited
                              : l10n.modelAppsTabApplied,
                          style: textTheme.titleSmall,
                        ),
                      ),
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: colors.surfaceMuted,
                          borderRadius: BeautyRadii.pill,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: BeautySpacing.space8,
                            vertical: BeautySpacing.space4,
                          ),
                          child: Text(item.status, style: textTheme.labelSmall),
                        ),
                      ),
                    ],
                  ),
                  if (_staleChangedIds.contains(item.id)) ...[
                    const SizedBox(height: BeautySpacing.space8),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: colors.warningContainer,
                        borderRadius: BeautyRadii.sm,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(BeautySpacing.space8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              l10n.modelAppsTermsChanged,
                              style: textTheme.bodySmall?.copyWith(
                                color: colors.warning,
                              ),
                            ),
                            for (final d in computeTermsDiff(
                              item.previousTerms,
                              item.terms,
                            ))
                              Text('• $d', style: textTheme.labelSmall),
                          ],
                        ),
                      ),
                    ),
                  ],
                  if (!item.hasSentOffer && item.canWithdrawOrDecline) ...[
                    const SizedBox(height: BeautySpacing.space8),
                    Text(
                      l10n.modelAppsPendingProposal,
                      style: textTheme.bodySmall,
                    ),
                  ],
                  const SizedBox(height: BeautySpacing.space12),
                  Wrap(
                    spacing: BeautySpacing.space8,
                    runSpacing: BeautySpacing.space8,
                    children: [
                      if (item.hasSentOffer &&
                          (item.status == 'OFFERED' ||
                              item.status == 'COUNTER_PROPOSED')) ...[
                        AppButton(
                          label: l10n.modelAppsAcceptOfferCta,
                          size: AppButtonSize.sm,
                          onPressed: _busy ? null : () => _approve(item),
                        ),
                        AppButton(
                          label: l10n.modelAppsCounterCta,
                          variant: AppButtonVariant.outline,
                          size: AppButtonSize.sm,
                          onPressed: _busy ? null : () => _counter(item),
                        ),
                      ],
                      if (item.canWithdrawOrDecline)
                        AppButton(
                          label: isInviteTab
                              ? l10n.modelAppsDeclineCta
                              : l10n.modelAppsWithdrawCta,
                          variant: AppButtonVariant.destructive,
                          size: AppButtonSize.sm,
                          onPressed: _busy
                              ? null
                              : () => _respond(
                                  item,
                                  isInviteTab ? 'DECLINE' : 'WITHDRAW',
                                ),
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
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppTopBar(title: l10n.modelAppsTitle),
        body: SafeArea(
          top: false,
          child: Column(
            children: [
              TabBar(
                tabs: [
                  Tab(text: l10n.modelAppsTabApplied),
                  Tab(text: l10n.modelAppsTabInvited),
                ],
              ),
              Expanded(
                child: AsyncStateView<List<ModelApplicationItem>>(
                  status: _status,
                  data: _items,
                  onRetry: _load,
                  dataBuilder: (context, items) => TabBarView(
                    children: [
                      _buildList(
                        context,
                        items.where((i) => i.isApplied).toList(growable: false),
                        isInviteTab: false,
                      ),
                      _buildList(
                        context,
                        items.where((i) => i.isInvited).toList(growable: false),
                        isInviteTab: true,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
