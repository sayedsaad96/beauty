import 'package:beauty/core/format/money.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/booking_admin/data/booking_admin_repository.dart';
import 'package:beauty/features/booking_admin/domain/booking_admin_models.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

class BusinessBookingsScreen extends ConsumerStatefulWidget {
  const BusinessBookingsScreen({
    required this.brandId,
    this.onBack,
    this.onOpenBooking,
    super.key,
  });

  final String brandId;
  final VoidCallback? onBack;
  final ValueChanged<String>? onOpenBooking;

  @override
  ConsumerState<BusinessBookingsScreen> createState() =>
      _BusinessBookingsScreenState();
}

class _BusinessBookingsScreenState
    extends ConsumerState<BusinessBookingsScreen> {
  AsyncViewStatus _status = AsyncViewStatus.loading;
  List<BusinessBookingSummary> _rows = const [];
  String? _originFilter;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _status = AsyncViewStatus.loading);
    try {
      final rows = await ref
          .read(bookingAdminRepositoryProvider)
          .fetchBookings(widget.brandId, origin: _originFilter);
      if (!mounted) return;
      setState(() {
        _rows = rows;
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
    return Scaffold(
      appBar: AppTopBar(
        title: l10n.businessBookingsTitle,
        backLabel: widget.onBack == null ? null : l10n.designBack,
        onBack: widget.onBack,
      ),
      body: SafeArea(
        top: false,
        child: AsyncStateView<List<BusinessBookingSummary>>(
          status: _status,
          data: _rows,
          onRetry: _load,
          dataBuilder: (context, items) => ListView(
            padding: const EdgeInsets.all(BeautySpacing.gutter),
            children: [
              Wrap(
                spacing: BeautySpacing.space8,
                children: [
                  ChoiceChip(
                    label: Text(l10n.portfolioFilterAll),
                    selected: _originFilter == null,
                    onSelected: (_) {
                      setState(() => _originFilter = null);
                      _load();
                    },
                  ),
                  ChoiceChip(
                    label: Text(l10n.todayOriginMarketplace),
                    selected: _originFilter == 'MARKETPLACE_DISCOVERY',
                    onSelected: (_) {
                      setState(() => _originFilter = 'MARKETPLACE_DISCOVERY');
                      _load();
                    },
                  ),
                  ChoiceChip(
                    label: Text(l10n.todayOriginShareLink),
                    selected: _originFilter == 'BRAND_SHARE_LINK',
                    onSelected: (_) {
                      setState(() => _originFilter = 'BRAND_SHARE_LINK');
                      _load();
                    },
                  ),
                  ChoiceChip(
                    label: Text(l10n.todayOriginManual),
                    selected: _originFilter == 'MANUAL_EXTERNAL',
                    onSelected: (_) {
                      setState(() => _originFilter = 'MANUAL_EXTERNAL');
                      _load();
                    },
                  ),
                ],
              ),
              const SizedBox(height: BeautySpacing.space12),
              if (items.isEmpty)
                EmptyState(message: l10n.clientBookingsEmpty)
              else
                for (final b in items) ...[
                  AppCard(
                    onPressed: widget.onOpenBooking == null
                        ? null
                        : () => widget.onOpenBooking!(b.id),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                b.code,
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                              Text('${b.bookingStatus} · ${b.bookingOrigin}'),
                              Text(formatEgp((b.totalSnapshot * 100).round())),
                            ],
                          ),
                        ),
                        const Icon(LucideIcons.chevronLeft),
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
