import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/auth/data/auth_repository.dart';
import 'package:beauty/features/notifications/data/notifications_repository.dart';
import 'package:beauty/features/notifications/data/push_token_manager.dart';
import 'package:beauty/features/notifications/domain/notification_models.dart';
import 'package:beauty/features/notifications/presentation/notification_permission_sheet.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class NotificationsInboxScreen extends ConsumerStatefulWidget {
  const NotificationsInboxScreen({this.onOpenRoute, this.onBack, super.key});

  final ValueChanged<String>? onOpenRoute;
  final VoidCallback? onBack;

  @override
  ConsumerState<NotificationsInboxScreen> createState() =>
      _NotificationsInboxScreenState();
}

class _NotificationsInboxScreenState
    extends ConsumerState<NotificationsInboxScreen> {
  AsyncViewStatus _status = AsyncViewStatus.loading;
  List<NotificationItem> _items = const [];
  String? _categoryFilter;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _status = AsyncViewStatus.loading);
    try {
      final list = await ref
          .read(notificationsRepositoryProvider)
          .fetchNotifications(category: _categoryFilter);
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

  Future<void> _markReadAndOpen(NotificationItem item) async {
    if (item.isUnread) {
      await ref.read(notificationsRepositoryProvider).markRead(item.id);
      if (!mounted) return;
      setState(() {
        _items = _items
            .map(
              (n) => n.id == item.id
                  ? n.copyWith(readAt: DateTime.now().toUtc())
                  : n,
            )
            .toList(growable: false);
      });
    }
    final route = resolveNotificationRoute(item);
    if (route != null && widget.onOpenRoute != null) {
      widget.onOpenRoute!(route);
    }
  }

  Future<void> _markAllRead() async {
    await ref.read(notificationsRepositoryProvider).markAllRead();
    await _load();
  }

  Future<void> _requestPushPermission() async {
    final allowed = await showModalBottomSheet<bool>(
      context: context,
      builder: (_) => const NotificationPermissionSheet(),
    );
    if (allowed != true || !mounted) return;
    final userId = ref.read(authRepositoryProvider).currentSession()?.userId;
    if (userId == null || userId.isEmpty) return;
    await ref
        .read(pushTokenManagerProvider)
        .syncForSignedInUser(userId: userId, requestPermission: true);
  }

  String _catLabel(AppLocalizations l10n, String? cat) => switch (cat) {
    'BOOKING_TRANSACTIONAL' => l10n.notificationsFilterBooking,
    'COLLABORATION_OPERATIONAL' => l10n.notificationsFilterCollab,
    'SAFETY_ALERT' => l10n.notificationsFilterSafety,
    _ => l10n.notificationsFilterAll,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = BeautyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;
    final hasUnread = _items.any((n) => n.isUnread);

    return Scaffold(
      appBar: AppTopBar(title: l10n.notificationsTitle, onBack: widget.onBack),
      body: SafeArea(
        top: false,
        child: AsyncStateView<List<NotificationItem>>(
          status: _status,
          data: _items,
          onRetry: _load,
          dataBuilder: (context, items) => RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              padding: const EdgeInsets.all(BeautySpacing.gutter),
              children: [
                Text(
                  l10n.notificationsDisabledNote,
                  style: textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: BeautySpacing.space8),
                Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: AppButton(
                    label: l10n.notificationsPermissionAllow,
                    variant: AppButtonVariant.ghost,
                    size: AppButtonSize.sm,
                    onPressed: _requestPushPermission,
                  ),
                ),
                if (hasUnread) ...[
                  const SizedBox(height: BeautySpacing.space8),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: AppButton(
                      label: l10n.notificationsMarkAllRead,
                      variant: AppButtonVariant.ghost,
                      size: AppButtonSize.sm,
                      onPressed: _markAllRead,
                    ),
                  ),
                ],
                const SizedBox(height: BeautySpacing.space8),
                Wrap(
                  spacing: BeautySpacing.space8,
                  children: [
                    for (final cat in const [
                      null,
                      'BOOKING_TRANSACTIONAL',
                      'COLLABORATION_OPERATIONAL',
                      'SAFETY_ALERT',
                    ])
                      ChoiceChip(
                        label: Text(_catLabel(l10n, cat)),
                        selected: _categoryFilter == cat,
                        onSelected: (_) {
                          _categoryFilter = cat;
                          _load();
                        },
                      ),
                  ],
                ),
                const SizedBox(height: BeautySpacing.space12),
                if (items.isEmpty)
                  EmptyState(message: l10n.notificationsEmpty)
                else
                  for (final item in items) ...[
                    AppCard(
                      onPressed: () => _markReadAndOpen(item),
                      child: Row(
                        children: [
                          if (item.isUnread) ...[
                            Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: colors.primary,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: BeautySpacing.space8),
                          ],
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  notificationTitleAr(item.templateKey),
                                  style: item.isUnread
                                      ? textTheme.titleSmall
                                      : textTheme.bodyMedium,
                                ),
                                Text(
                                  _catLabel(l10n, item.category),
                                  style: textTheme.labelSmall,
                                ),
                              ],
                            ),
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
      ),
    );
  }
}
