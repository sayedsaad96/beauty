import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/collab_shared/agreement/data/agreement_repository.dart';
import 'package:beauty/features/collab_shared/agreement/domain/agreement_models.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

class BusinessSessionsScreen extends ConsumerStatefulWidget {
  const BusinessSessionsScreen({
    required this.brandId,
    this.onOpenSession,
    this.onBack,
    super.key,
  });

  final String brandId;
  final ValueChanged<String>? onOpenSession;
  final VoidCallback? onBack;

  @override
  ConsumerState<BusinessSessionsScreen> createState() =>
      _BusinessSessionsScreenState();
}

class _BusinessSessionsScreenState
    extends ConsumerState<BusinessSessionsScreen> {
  AsyncViewStatus _status = AsyncViewStatus.loading;
  List<BusinessSessionSummary> _items = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _status = AsyncViewStatus.loading);
    try {
      final list = await ref
          .read(agreementRepositoryProvider)
          .fetchBrandSessions(widget.brandId);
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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppTopBar(title: l10n.sessionsTitle, onBack: widget.onBack),
      body: SafeArea(
        top: false,
        child: AsyncStateView<List<BusinessSessionSummary>>(
          status: _status,
          data: _items,
          onRetry: _load,
          dataBuilder: (context, items) => RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              padding: const EdgeInsets.all(BeautySpacing.gutter),
              children: [
                if (items.isEmpty)
                  EmptyState(message: l10n.sessionsEmpty)
                else
                  for (final s in items) ...[
                    AppCard(
                      onPressed: widget.onOpenSession == null
                          ? null
                          : () => widget.onOpenSession!(s.sessionId),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(s.title, style: textTheme.titleMedium),
                                const SizedBox(height: BeautySpacing.space4),
                                Text(
                                  l10n.sessionOccupancyLabel(
                                    s.occupiedSeats,
                                    s.modelSlots,
                                  ),
                                  style: textTheme.bodySmall,
                                ),
                              ],
                            ),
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
      ),
    );
  }
}
