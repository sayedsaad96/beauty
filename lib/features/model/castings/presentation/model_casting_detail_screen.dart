import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/app_toast.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/model/castings/data/model_castings_repository.dart';
import 'package:beauty/features/model/castings/domain/model_casting_models.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

class ModelCastingDetailScreen extends ConsumerStatefulWidget {
  const ModelCastingDetailScreen({
    required this.castingId,
    this.onReportCasting,
    this.onBlockBrand,
    this.onBack,
    super.key,
  });

  final String castingId;
  final VoidCallback? onReportCasting;
  final VoidCallback? onBlockBrand;
  final VoidCallback? onBack;

  @override
  ConsumerState<ModelCastingDetailScreen> createState() =>
      _ModelCastingDetailScreenState();
}

class _ModelCastingDetailScreenState
    extends ConsumerState<ModelCastingDetailScreen> {
  final _uuid = const Uuid();
  AsyncViewStatus _status = AsyncViewStatus.loading;
  ModelCastingItem? _item;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _status = AsyncViewStatus.loading);
    try {
      final item = await ref
          .read(modelCastingsRepositoryProvider)
          .fetchCastingDetail(widget.castingId);
      if (!mounted) return;
      if (item == null) {
        setState(() => _status = AsyncViewStatus.notFound);
        return;
      }
      setState(() {
        _item = item;
        _status = AsyncViewStatus.data;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _status = AsyncViewStatus.error);
    }
  }

  Future<void> _openApplySheet(ModelCastingItem item) async {
    final note = await showModalBottomSheet<String?>(
      context: context,
      isScrollControlled: true,
      builder: (_) => const _ApplyNoteSheet(),
    );
    if (note == null || !mounted || _submitting) return;
    setState(() => _submitting = true);
    final res = await ref
        .read(modelCastingsRepositoryProvider)
        .apply(castingId: item.id, note: note, intentId: _uuid.v4());
    if (!mounted) return;
    setState(() => _submitting = false);
    final l10n = AppLocalizations.of(context)!;
    if (res.isSuccess) {
      AppToast.show(
        context,
        l10n.modelOppsApplySentToast,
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
      appBar: AppTopBar(
        title: l10n.modelOppsDetailTitle,
        onBack: widget.onBack,
        actions: [
          if (widget.onReportCasting != null)
            IconButton(
              tooltip: l10n.directoryReportCta,
              icon: const Icon(LucideIcons.flag),
              onPressed: widget.onReportCasting,
            ),
          if (widget.onBlockBrand != null)
            IconButton(
              tooltip: l10n.directoryBlockCta,
              icon: const Icon(LucideIcons.ban),
              onPressed: widget.onBlockBrand,
            ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: AsyncStateView<ModelCastingItem>(
          status: _status,
          data: _item,
          onRetry: _load,
          dataBuilder: (context, item) => ListView(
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
                        item.title,
                        style: textTheme.headlineSmall?.copyWith(
                          color: colors.champagne,
                        ),
                      ),
                      const SizedBox(height: BeautySpacing.space4),
                      Text(
                        item.compensationSummary,
                        style: textTheme.bodyMedium?.copyWith(
                          color: colors.champagne,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: BeautySpacing.space16),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(item.description, style: textTheme.bodyMedium),
                    const SizedBox(height: BeautySpacing.space12),
                    Text(
                      '${item.venueName} · ${item.venueType}',
                      style: textTheme.bodySmall,
                    ),
                    Text(
                      item.startsAt.toLocal().toString().substring(0, 16),
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: BeautySpacing.space16),
              if (item.alreadyApplied)
                AppCard(
                  child: Text(
                    l10n.modelOppsAlreadyApplied,
                    style: textTheme.titleSmall,
                    textAlign: TextAlign.center,
                  ),
                )
              else if (item.isFilled)
                AppCard(
                  child: Text(
                    l10n.castingsFilledBadge,
                    style: textTheme.titleSmall?.copyWith(
                      color: colors.warning,
                    ),
                    textAlign: TextAlign.center,
                  ),
                )
              else ...[
                Text(
                  l10n.modelOppsFreeApplyNote,
                  style: textTheme.bodySmall,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: BeautySpacing.space8),
                AppButton(
                  label: l10n.modelOppsApplyCta,
                  loading: _submitting,
                  onPressed: () => _openApplySheet(item),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _ApplyNoteSheet extends StatefulWidget {
  const _ApplyNoteSheet();

  @override
  State<_ApplyNoteSheet> createState() => _ApplyNoteSheetState();
}

class _ApplyNoteSheetState extends State<_ApplyNoteSheet> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          BeautySpacing.gutter,
          BeautySpacing.space16,
          BeautySpacing.gutter,
          MediaQuery.of(context).viewInsets.bottom + BeautySpacing.space24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.modelOppsFreeApplyNote,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: BeautySpacing.space12),
            TextField(
              controller: _ctrl,
              maxLength: 300,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: l10n.modelOppsApplyNoteLabel,
              ),
            ),
            const SizedBox(height: BeautySpacing.space12),
            AppButton(
              label: l10n.modelOppsApplyCta,
              onPressed: () => Navigator.of(context).pop(_ctrl.text),
            ),
          ],
        ),
      ),
    );
  }
}
