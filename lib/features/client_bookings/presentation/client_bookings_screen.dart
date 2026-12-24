import 'package:beauty/core/format/money.dart';
import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/client_bookings/data/client_bookings_repository.dart';
import 'package:beauty/features/client_bookings/domain/client_booking_models.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

class ClientBookingsScreen extends ConsumerStatefulWidget {
  const ClientBookingsScreen({this.onSignIn, this.onOpenBooking, super.key});

  final VoidCallback? onSignIn;
  final ValueChanged<String>? onOpenBooking;

  @override
  ConsumerState<ClientBookingsScreen> createState() =>
      _ClientBookingsScreenState();
}

class _ClientBookingsScreenState extends ConsumerState<ClientBookingsScreen> {
  AsyncViewStatus _status = AsyncViewStatus.loading;
  List<ClientBookingSummary> _bookings = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final repo = ref.read(clientBookingsRepositoryProvider);
    if (!repo.isAuthenticated) {
      setState(() => _status = AsyncViewStatus.authExpired);
      return;
    }
    setState(() => _status = AsyncViewStatus.loading);
    try {
      final rows = await repo.fetchMyBookings();
      if (!mounted) return;
      setState(() {
        _bookings = rows;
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
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(l10n.clientBookingsTitle),
          bottom: _status == AsyncViewStatus.data
              ? TabBar(
                  tabs: [
                    Tab(text: l10n.clientBookingsTabUpcoming),
                    Tab(text: l10n.clientBookingsTabPast),
                  ],
                )
              : null,
        ),
        body: SafeArea(
          top: false,
          child: _status == AsyncViewStatus.authExpired
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(BeautySpacing.gutter),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(l10n.clientBookingsGuestPrompt),
                        const SizedBox(height: BeautySpacing.space12),
                        AppButton(
                          label: l10n.homeSignInCta,
                          onPressed: widget.onSignIn,
                        ),
                      ],
                    ),
                  ),
                )
              : AsyncStateView<List<ClientBookingSummary>>(
                  status: _status,
                  data: _bookings,
                  onRetry: _load,
                  dataBuilder: (context, items) {
                    final upcoming = items
                        .where((b) => !b.isPast)
                        .toList(growable: false);
                    final past = items
                        .where((b) => b.isPast)
                        .toList(growable: false);
                    return TabBarView(
                      children: [
                        _buildList(context, upcoming),
                        _buildList(context, past),
                      ],
                    );
                  },
                ),
        ),
      ),
    );
  }

  Widget _buildList(BuildContext context, List<ClientBookingSummary> items) {
    final l10n = AppLocalizations.of(context)!;
    if (items.isEmpty) {
      return Center(child: EmptyState(message: l10n.clientBookingsEmpty));
    }
    final colors = BeautyTokens.of(context);
    return ListView(
      padding: const EdgeInsets.all(BeautySpacing.gutter),
      children: [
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
                      const SizedBox(height: BeautySpacing.space4),
                      Text(
                        bookingStatusExplainerAr(b.bookingStatus),
                        style: Theme.of(context).textTheme.bodySmall
                            ?.copyWith(color: colors.onSurfaceVariant),
                      ),
                      const SizedBox(height: BeautySpacing.space4),
                      Text(formatEgp((b.totalSnapshot * 100).round())),
                    ],
                  ),
                ),
                const Icon(LucideIcons.chevronLeft),
              ],
            ),
          ),
          const SizedBox(height: BeautySpacing.space12),
        ],
      ],
    );
  }
}
