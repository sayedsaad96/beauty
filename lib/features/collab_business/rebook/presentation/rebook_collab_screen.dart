import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/app_toast.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/collab_business/rebook/data/rebook_collab_repository.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

class RebookCollabScreen extends ConsumerStatefulWidget {
  const RebookCollabScreen({
    required this.agreementId,
    this.onCompleted,
    this.onBack,
    super.key,
  });

  final String agreementId;
  final ValueChanged<String>? onCompleted;
  final VoidCallback? onBack;

  @override
  ConsumerState<RebookCollabScreen> createState() => _RebookCollabScreenState();
}

class _RebookCollabScreenState extends ConsumerState<RebookCollabScreen> {
  final _uuid = const Uuid();
  AsyncViewStatus _status = AsyncViewStatus.loading;
  RebookCollabSeed? _seed;
  DateTime _startsAt = DateTime.now().toUtc().add(const Duration(days: 7));
  DateTime _endsAt = DateTime.now().toUtc().add(
    const Duration(days: 7, hours: 3),
  );
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _status = AsyncViewStatus.loading);
    try {
      final seed = await ref
          .read(rebookCollabRepositoryProvider)
          .fetchSeed(widget.agreementId);
      if (!mounted) return;
      setState(() {
        _seed = seed;
        _startsAt = seed.defaultStartsAt;
        _endsAt = seed.defaultEndsAt;
        _status = AsyncViewStatus.data;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _status = AsyncViewStatus.error);
    }
  }

  Future<void> _pick({required bool isStart}) async {
    final base = isStart ? _startsAt.toLocal() : _endsAt.toLocal();
    final d = await showDatePicker(
      context: context,
      initialDate: base,
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (d == null || !mounted) return;
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(base),
    );
    if (t == null || !mounted) return;
    final dt = DateTime(d.year, d.month, d.day, t.hour, t.minute).toUtc();
    setState(() {
      if (isStart) {
        _startsAt = dt;
        if (!_endsAt.isAfter(_startsAt)) {
          _endsAt = _startsAt.add(const Duration(hours: 2));
        }
      } else {
        _endsAt = dt;
      }
    });
  }

  Future<void> _send(RebookCollabSeed seed) async {
    final l10n = AppLocalizations.of(context)!;
    if (_submitting || !_endsAt.isAfter(_startsAt)) {
      AppToast.show(
        context,
        l10n.termsValidationError,
        tone: AppToastTone.danger,
      );
      return;
    }
    setState(() => _submitting = true);
    final res = await ref
        .read(rebookCollabRepositoryProvider)
        .sendRebookInvite(
          agreementId: seed.agreementId,
          expectedVersion: seed.version,
          startsAt: _startsAt,
          endsAt: _endsAt,
          intentId: _uuid.v4(),
        );
    if (!mounted) return;
    setState(() => _submitting = false);
    if (res.isSuccess) {
      AppToast.show(
        context,
        l10n.rebookCollabSentToast,
        tone: AppToastTone.success,
      );
      widget.onCompleted?.call(res.value!);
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
      appBar: AppTopBar(title: l10n.rebookCollabTitle, onBack: widget.onBack),
      body: SafeArea(
        top: false,
        child: AsyncStateView<RebookCollabSeed>(
          status: _status,
          data: _seed,
          onRetry: _load,
          dataBuilder: (context, seed) => ListView(
            padding: const EdgeInsets.all(BeautySpacing.gutter),
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.warningContainer,
                  borderRadius: BeautyRadii.md,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(BeautySpacing.space12),
                  child: Text(
                    l10n.rebookCollabBanner,
                    style: textTheme.bodySmall?.copyWith(color: colors.warning),
                  ),
                ),
              ),
              const SizedBox(height: BeautySpacing.space12),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(l10n.castingsStartsAtLabel),
                      subtitle: Text(
                        _startsAt.toLocal().toString().substring(0, 16),
                      ),
                      onTap: () => _pick(isStart: true),
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(l10n.castingsEndsAtLabel),
                      subtitle: Text(
                        _endsAt.toLocal().toString().substring(0, 16),
                      ),
                      onTap: () => _pick(isStart: false),
                    ),
                    const SizedBox(height: BeautySpacing.space8),
                    Text(
                      l10n.rebookCollabVerificationNote,
                      style: textTheme.bodySmall,
                    ),
                    const SizedBox(height: BeautySpacing.space4),
                    Text(
                      l10n.rebookCollabRightsOffNote,
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: BeautySpacing.space16),
              AppButton(
                label: l10n.rebookCollabSendCta,
                loading: _submitting,
                onPressed: () => _send(seed),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
