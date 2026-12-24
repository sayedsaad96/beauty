import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/app_toast.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/collab_shared/agreement/data/agreement_repository.dart';
import 'package:beauty/features/collab_shared/agreement/domain/agreement_models.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

class BusinessSessionDetailScreen extends ConsumerStatefulWidget {
  const BusinessSessionDetailScreen({
    required this.brandId,
    required this.sessionId,
    this.onOpenAgreement,
    this.onRebook,
    this.onBack,
    super.key,
  });

  final String brandId;
  final String sessionId;
  final ValueChanged<String>? onOpenAgreement;
  final ValueChanged<String>? onRebook;
  final VoidCallback? onBack;

  @override
  ConsumerState<BusinessSessionDetailScreen> createState() =>
      _BusinessSessionDetailScreenState();
}

class _BusinessSessionDetailScreenState
    extends ConsumerState<BusinessSessionDetailScreen> {
  final _uuid = const Uuid();
  AsyncViewStatus _status = AsyncViewStatus.loading;
  BusinessSessionDetailData? _data;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _status = AsyncViewStatus.loading);
    try {
      final data = await ref
          .read(agreementRepositoryProvider)
          .fetchBrandSessionDetail(
            brandId: widget.brandId,
            sessionId: widget.sessionId,
          );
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

  Future<void> _complete(BusinessSessionSummary s) async {
    if (_busy) return;
    setState(() => _busy = true);
    final res = await ref
        .read(agreementRepositoryProvider)
        .completeSession(
          sessionId: s.sessionId,
          expectedVersion: s.sessionVersion,
          intentId: _uuid.v4(),
        );
    if (!mounted) return;
    setState(() => _busy = false);
    final l10n = AppLocalizations.of(context)!;
    if (res.isSuccess) {
      AppToast.show(
        context,
        l10n.agreementActionDoneToast,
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
    final colors = BeautyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppTopBar(title: l10n.sessionDetailTitle, onBack: widget.onBack),
      body: SafeArea(
        top: false,
        child: AsyncStateView<BusinessSessionDetailData>(
          status: _status,
          data: _data,
          onRetry: _load,
          dataBuilder: (context, data) => ListView(
            padding: const EdgeInsets.all(BeautySpacing.gutter),
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.plumDeep,
                  borderRadius: BeautyRadii.lg,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(BeautySpacing.space16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        data.summary.title,
                        style: textTheme.titleLarge?.copyWith(
                          color: colors.champagne,
                        ),
                      ),
                      const SizedBox(height: BeautySpacing.space4),
                      Text(
                        l10n.sessionOccupancyLabel(
                          data.summary.occupiedSeats,
                          data.summary.modelSlots,
                        ),
                        style: textTheme.bodySmall?.copyWith(
                          color: colors.champagne,
                        ),
                      ),
                      const SizedBox(height: BeautySpacing.space8),
                      Text(
                        l10n.sessionAmendNote,
                        style: textTheme.labelSmall?.copyWith(
                          color: colors.champagne,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: BeautySpacing.space12),
              if (data.summary.status == 'SCHEDULED' && data.canSign) ...[
                AppButton(
                  label: l10n.sessionCompleteCta,
                  loading: _busy,
                  onPressed: () => _complete(data.summary),
                ),
                const SizedBox(height: BeautySpacing.space16),
              ],
              for (var i = 0; i < data.agreements.length; i++) ...[
                AppCard(
                  onPressed: widget.onOpenAgreement == null
                      ? null
                      : () => widget.onOpenAgreement!(
                          data.agreements[i].agreementId,
                        ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${l10n.sessionModelCardTitle} #${i + 1}',
                              style: textTheme.titleSmall,
                            ),
                            Text(
                              data.agreements[i].status,
                              style: textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      if (widget.onRebook != null &&
                          data.agreements[i].status == 'CONFIRMED')
                        TextButton(
                          onPressed: () =>
                              widget.onRebook!(data.agreements[i].agreementId),
                          child: Text(l10n.agreementRebookCta),
                        ),
                      const ExcludeSemantics(
                        child: Icon(LucideIcons.chevronLeft),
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
    );
  }
}
