import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/model/collaborations/data/model_collaborations_repository.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

class ModelCollaborationsScreen extends ConsumerStatefulWidget {
  const ModelCollaborationsScreen({
    this.onOpenAgreement,
    this.onStartVerification,
    super.key,
  });

  final ValueChanged<String>? onOpenAgreement;
  final VoidCallback? onStartVerification;

  @override
  ConsumerState<ModelCollaborationsScreen> createState() =>
      _ModelCollaborationsScreenState();
}

class _ModelCollaborationsScreenState
    extends ConsumerState<ModelCollaborationsScreen> {
  AsyncViewStatus _status = AsyncViewStatus.loading;
  ModelCollabsOverview? _data;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _status = AsyncViewStatus.loading);
    try {
      final data = await ref
          .read(modelCollaborationsRepositoryProvider)
          .fetchOverview();
      if (!mounted) return;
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
    final colors = BeautyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppTopBar(title: l10n.modelCollabsTitle),
      body: SafeArea(
        top: false,
        child: AsyncStateView<ModelCollabsOverview>(
          status: _status,
          data: _data,
          onRetry: _load,
          dataBuilder: (context, data) => RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              padding: const EdgeInsets.all(BeautySpacing.gutter),
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.plumDeep,
                    borderRadius: BeautyRadii.md,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(BeautySpacing.space12),
                    child: Text(
                      l10n.modelCollabsIsolationBanner,
                      style: textTheme.bodySmall?.copyWith(
                        color: colors.champagne,
                      ),
                    ),
                  ),
                ),
                if (data.eligibilityState == 'PENDING_REVIEW') ...[
                  const SizedBox(height: BeautySpacing.space12),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.warningContainer,
                      borderRadius: BeautyRadii.md,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(BeautySpacing.space12),
                      child: Text(
                        l10n.modelCollabsEligibilityPending,
                        style: textTheme.bodySmall?.copyWith(
                          color: colors.warning,
                        ),
                      ),
                    ),
                  ),
                ] else if (data.eligibilityState ==
                    'ADDITIONAL_EVIDENCE_REQUIRED') ...[
                  const SizedBox(height: BeautySpacing.space12),
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.warningContainer,
                      borderRadius: BeautyRadii.md,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(BeautySpacing.space12),
                      child: Text(
                        l10n.modelCollabsAdditionalEvidence,
                        style: textTheme.bodySmall?.copyWith(
                          color: colors.warning,
                        ),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: BeautySpacing.space16),
                if (data.agreements.isEmpty)
                  EmptyState(message: l10n.modelCollabsEmpty)
                else
                  for (final ag in data.agreements) ...[
                    AppCard(
                      onPressed: widget.onOpenAgreement == null
                          ? null
                          : () => widget.onOpenAgreement!(ag.agreementId),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  ag.status,
                                  style: textTheme.titleSmall,
                                ),
                              ),
                              const ExcludeSemantics(
                                child: Icon(LucideIcons.chevronLeft),
                              ),
                            ],
                          ),
                          if (ag.status == 'AWAITING_VERIFICATION' &&
                              widget.onStartVerification != null) ...[
                            const SizedBox(height: BeautySpacing.space8),
                            AppButton(
                              label: l10n.modelCollabsVerifyCta,
                              size: AppButtonSize.sm,
                              onPressed: widget.onStartVerification,
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: BeautySpacing.space12),
                  ],
                if (data.busySlots.isNotEmpty) ...[
                  const SizedBox(height: BeautySpacing.space16),
                  Text(
                    l10n.modelCollabsBusySlotsTitle,
                    style: textTheme.titleMedium,
                  ),
                  const SizedBox(height: BeautySpacing.space8),
                  for (final slot in data.busySlots)
                    Padding(
                      padding: const EdgeInsets.only(
                        bottom: BeautySpacing.space8,
                      ),
                      child: AppCard(
                        child: Text(
                          slot.periodText,
                          style: textTheme.bodySmall,
                        ),
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
