import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/safety/data/safety_repository.dart';
import 'package:beauty/features/safety/domain/safety_models.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class MyReportsScreen extends ConsumerStatefulWidget {
  const MyReportsScreen({this.onBack, super.key});

  final VoidCallback? onBack;

  @override
  ConsumerState<MyReportsScreen> createState() => _MyReportsScreenState();
}

class _MyReportsScreenState extends ConsumerState<MyReportsScreen> {
  AsyncViewStatus _status = AsyncViewStatus.loading;
  List<MyReportItem> _items = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _status = AsyncViewStatus.loading);
    try {
      final list = await ref.read(safetyRepositoryProvider).fetchMyReports();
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
      appBar: AppTopBar(title: l10n.safetyReportsTitle, onBack: widget.onBack),
      body: SafeArea(
        top: false,
        child: AsyncStateView<List<MyReportItem>>(
          status: _status,
          data: _items,
          onRetry: _load,
          dataBuilder: (context, items) => ListView(
            padding: const EdgeInsets.all(BeautySpacing.gutter),
            children: [
              if (items.isEmpty)
                EmptyState(message: l10n.safetyReportsEmpty)
              else
                for (final item in items) ...[
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(item.status, style: textTheme.titleSmall),
                        Text(
                          item.createdAt.toLocal().toString().substring(0, 16),
                          style: textTheme.bodySmall,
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
