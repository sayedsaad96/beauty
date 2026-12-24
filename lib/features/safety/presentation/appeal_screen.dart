import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/app_toast.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/safety/data/safety_repository.dart';
import 'package:beauty/features/safety/domain/safety_models.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

class AppealScreen extends ConsumerStatefulWidget {
  const AppealScreen({this.onBack, super.key});

  final VoidCallback? onBack;

  @override
  ConsumerState<AppealScreen> createState() => _AppealScreenState();
}

class _AppealScreenState extends ConsumerState<AppealScreen> {
  final _uuid = const Uuid();
  AsyncViewStatus _status = AsyncViewStatus.loading;
  List<MyDecisionItem> _items = const [];
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _status = AsyncViewStatus.loading);
    try {
      final list = await ref.read(safetyRepositoryProvider).fetchMyDecisions();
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

  Future<void> _openAppealDialog(MyDecisionItem item) async {
    final note = await showDialog<String>(
      context: context,
      builder: (_) => const _AppealDialog(),
    );
    if (note == null || note.trim().isEmpty || !mounted || _busy) return;
    setState(() => _busy = true);
    final res = await ref
        .read(safetyRepositoryProvider)
        .submitAppeal(decisionId: item.id, note: note, intentId: _uuid.v4());
    if (!mounted) return;
    setState(() => _busy = false);
    final l10n = AppLocalizations.of(context)!;
    if (res.isSuccess) {
      AppToast.show(
        context,
        l10n.safetyAppealSentToast,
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
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppTopBar(title: l10n.safetyAppealsTitle, onBack: widget.onBack),
      body: SafeArea(
        top: false,
        child: AsyncStateView<List<MyDecisionItem>>(
          status: _status,
          data: _items,
          onRetry: _load,
          dataBuilder: (context, items) => ListView(
            padding: const EdgeInsets.all(BeautySpacing.gutter),
            children: [
              if (items.isEmpty)
                EmptyState(message: l10n.safetyAppealsEmpty)
              else
                for (final item in items) ...[
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          '${item.caseCode} · ${item.decisionCode}',
                          style: textTheme.titleSmall,
                        ),
                        if (item.decisionReason != null &&
                            item.decisionReason!.trim().isNotEmpty) ...[
                          const SizedBox(height: BeautySpacing.space4),
                          Text(
                            item.decisionReason!,
                            style: textTheme.bodySmall,
                          ),
                        ],
                        const SizedBox(height: BeautySpacing.space8),
                        AppButton(
                          label: l10n.safetyAppealCta,
                          variant: AppButtonVariant.outline,
                          size: AppButtonSize.sm,
                          onPressed: _busy
                              ? null
                              : () => _openAppealDialog(item),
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

class _AppealDialog extends StatefulWidget {
  const _AppealDialog();

  @override
  State<_AppealDialog> createState() => _AppealDialogState();
}

class _AppealDialogState extends State<_AppealDialog> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(l10n.safetyAppealCta),
      content: TextField(
        controller: _ctrl,
        maxLength: 500,
        maxLines: 3,
        decoration: InputDecoration(labelText: l10n.safetyAppealNoteLabel),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.designCancel),
        ),
        AppButton(
          label: l10n.safetyReportSubmitCta,
          onPressed: () => Navigator.of(context).pop(_ctrl.text),
        ),
      ],
    );
  }
}
