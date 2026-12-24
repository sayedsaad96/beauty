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

class BlockedAccountsScreen extends ConsumerStatefulWidget {
  const BlockedAccountsScreen({this.onBack, super.key});

  final VoidCallback? onBack;

  @override
  ConsumerState<BlockedAccountsScreen> createState() =>
      _BlockedAccountsScreenState();
}

class _BlockedAccountsScreenState extends ConsumerState<BlockedAccountsScreen> {
  final _uuid = const Uuid();
  AsyncViewStatus _status = AsyncViewStatus.loading;
  List<BlockedUserItem> _items = const [];
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _status = AsyncViewStatus.loading);
    try {
      final list = await ref.read(safetyRepositoryProvider).fetchBlockedUsers();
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

  Future<void> _unblock(BlockedUserItem item) async {
    if (_busy) return;
    setState(() => _busy = true);
    final res = await ref
        .read(safetyRepositoryProvider)
        .unblock(
          targetType: 'USER',
          targetId: item.blockedUserId,
          intentId: _uuid.v4(),
        );
    if (!mounted) return;
    setState(() => _busy = false);
    final l10n = AppLocalizations.of(context)!;
    if (res.isSuccess) {
      AppToast.show(
        context,
        l10n.safetyUnblockedToast,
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
      appBar: AppTopBar(title: l10n.safetyBlocksTitle, onBack: widget.onBack),
      body: SafeArea(
        top: false,
        child: AsyncStateView<List<BlockedUserItem>>(
          status: _status,
          data: _items,
          onRetry: _load,
          dataBuilder: (context, items) => ListView(
            padding: const EdgeInsets.all(BeautySpacing.gutter),
            children: [
              if (items.isEmpty)
                EmptyState(message: l10n.safetyBlocksEmpty)
              else
                for (final item in items) ...[
                  AppCard(
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.blockedUserId,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        AppButton(
                          label: l10n.safetyUnblockCta,
                          variant: AppButtonVariant.outline,
                          size: AppButtonSize.sm,
                          onPressed: _busy ? null : () => _unblock(item),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: BeautySpacing.space8),
                ],
            ],
          ),
        ),
      ),
    );
  }
}
