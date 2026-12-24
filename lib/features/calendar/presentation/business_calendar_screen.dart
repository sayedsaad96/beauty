import 'package:beauty/core/time/cairo_time.dart';
import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/calendar/data/calendar_repository.dart';
import 'package:beauty/features/calendar/domain/calendar_models.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

class BusinessCalendarScreen extends ConsumerStatefulWidget {
  const BusinessCalendarScreen({
    required this.brandId,
    this.initialDate,
    this.onOpenBooking,
    this.onQuickAddManualBooking,
    this.onBlockTime,
    super.key,
  });

  final String brandId;
  final DateTime? initialDate;
  final ValueChanged<String>? onOpenBooking;
  final VoidCallback? onQuickAddManualBooking;
  final VoidCallback? onBlockTime;

  @override
  ConsumerState<BusinessCalendarScreen> createState() =>
      _BusinessCalendarScreenState();
}

class _BusinessCalendarScreenState
    extends ConsumerState<BusinessCalendarScreen> {
  AsyncViewStatus _status = AsyncViewStatus.loading;
  BusinessCalendarData? _data;
  late DateTime _selectedDay;
  bool _weekMode = false;
  String? _selectedBranchId;
  String? _selectedResourceId;

  @override
  void initState() {
    super.initState();
    final base = (widget.initialDate ?? DateTime.now()).toUtc();
    _selectedDay = DateTime.utc(base.year, base.month, base.day);
    _load();
  }

  Future<void> _load() async {
    setState(() => _status = AsyncViewStatus.loading);
    try {
      final rangeStart = _selectedDay;
      final rangeEnd = rangeStart.add(const Duration(days: 7));
      final data = await ref
          .read(businessCalendarRepositoryProvider)
          .fetchCalendar(
            brandId: widget.brandId,
            rangeStartUtc: rangeStart,
            rangeEndUtc: rangeEnd,
            branchId: _selectedBranchId,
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

  String _formatLocalTime(CalendarEventItem item) {
    try {
      final local = toBranchTime(item.startAtUtc, timeZone: item.timezone);
      final h = local.hour.toString().padLeft(2, '0');
      final m = local.minute.toString().padLeft(2, '0');
      return '$h:$m';
    } catch (_) {
      final h = item.startAtUtc.hour.toString().padLeft(2, '0');
      final m = item.startAtUtc.minute.toString().padLeft(2, '0');
      return '$h:$m UTC';
    }
  }

  Color _sourceColor(BeautyTokens colors, CalendarEventSource source) =>
      switch (source) {
        CalendarEventSource.marketplace => colors.primaryContainer,
        CalendarEventSource.brandLink => colors.secondaryContainer,
        CalendarEventSource.manual => colors.surfaceAccent,
        CalendarEventSource.collaboration => colors.warningContainer,
        CalendarEventSource.blocked => colors.dangerContainer,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = BeautyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;
    final days = List.generate(7, (i) => _selectedDay.add(Duration(days: i)));

    return Scaffold(
      appBar: AppBar(title: Text(l10n.calendarTitle)),
      body: SafeArea(
        top: false,
        child: AsyncStateView<BusinessCalendarData>(
          status: _status,
          data: _data,
          onRetry: _load,
          dataBuilder: (context, data) {
            final filtered = data.events.where((e) {
              if (_selectedResourceId != null &&
                  e.resourceId != _selectedResourceId) {
                return false;
              }
              if (!_weekMode) {
                final sameDay =
                    e.startAtUtc.year == _selectedDay.year &&
                    e.startAtUtc.month == _selectedDay.month &&
                    e.startAtUtc.day == _selectedDay.day;
                return sameDay;
              }
              return true;
            }).toList();

            return ListView(
              padding: const EdgeInsets.all(BeautySpacing.gutter),
              children: [
                SegmentedButton<bool>(
                  segments: [
                    ButtonSegment(value: false, label: Text(l10n.calendarDay)),
                    ButtonSegment(value: true, label: Text(l10n.calendarWeek)),
                  ],
                  selected: {_weekMode},
                  onSelectionChanged: (v) =>
                      setState(() => _weekMode = v.first),
                ),
                const SizedBox(height: BeautySpacing.space12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      for (final day in days)
                        Padding(
                          padding: const EdgeInsetsDirectional.only(
                            end: BeautySpacing.space8,
                          ),
                          child: InkWell(
                            borderRadius: BeautyRadii.md,
                            onTap: () => setState(() => _selectedDay = day),
                            child: DecoratedBox(
                              decoration: BoxDecoration(
                                color: day == _selectedDay
                                    ? colors.primaryContainer
                                    : colors.surfaceMuted,
                                borderRadius: BeautyRadii.md,
                              ),
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  minWidth: 66,
                                  minHeight: 66,
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: BeautySpacing.space8,
                                    vertical: BeautySpacing.space8,
                                  ),
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text('${day.day}/${day.month}'),
                                      Text(
                                        '${data.events.where((e) => e.startAtUtc.day == day.day && e.startAtUtc.month == day.month).length}',
                                        style: textTheme.labelSmall,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: BeautySpacing.space12),
                if (data.branches.length > 1) ...[
                  Wrap(
                    spacing: BeautySpacing.space8,
                    children: [
                      ChoiceChip(
                        label: Text(l10n.todayAllBranches),
                        selected: _selectedBranchId == null,
                        onSelected: (_) {
                          setState(() {
                            _selectedBranchId = null;
                            _selectedResourceId = null;
                          });
                          _load();
                        },
                      ),
                      for (final br in data.branches)
                        ChoiceChip(
                          label: Text(br.name),
                          selected: _selectedBranchId == br.id,
                          onSelected: (_) {
                            setState(() {
                              _selectedBranchId = br.id;
                              _selectedResourceId = null;
                            });
                            _load();
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: BeautySpacing.space8),
                ],
                if (data.resources.isNotEmpty) ...[
                  Wrap(
                    spacing: BeautySpacing.space8,
                    children: [
                      ChoiceChip(
                        label: Text(l10n.portfolioFilterAll),
                        selected: _selectedResourceId == null,
                        onSelected: (_) =>
                            setState(() => _selectedResourceId = null),
                      ),
                      for (final res in data.resources)
                        ChoiceChip(
                          label: Text(res.name),
                          selected: _selectedResourceId == res.id,
                          onSelected: (_) =>
                              setState(() => _selectedResourceId = res.id),
                        ),
                    ],
                  ),
                  const SizedBox(height: BeautySpacing.space8),
                ],
                Wrap(
                  spacing: BeautySpacing.space8,
                  runSpacing: BeautySpacing.space4,
                  children: [
                    for (final s in CalendarEventSource.values)
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: _sourceColor(colors, s),
                          borderRadius: BeautyRadii.pill,
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: BeautySpacing.space8,
                            vertical: BeautySpacing.space4,
                          ),
                          child: Text(
                            calendarSourceLabelAr(s),
                            style: textTheme.labelSmall,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: BeautySpacing.space12),
                Wrap(
                  spacing: BeautySpacing.space8,
                  children: [
                    if (widget.onQuickAddManualBooking != null)
                      AppButton(
                        label: l10n.todayQuickManualBooking,
                        size: AppButtonSize.sm,
                        onPressed: widget.onQuickAddManualBooking,
                      ),
                    if (widget.onBlockTime != null)
                      AppButton(
                        label: l10n.todayQuickBlockTime,
                        size: AppButtonSize.sm,
                        variant: AppButtonVariant.outline,
                        onPressed: widget.onBlockTime,
                      ),
                  ],
                ),
                const SizedBox(height: BeautySpacing.space16),
                if (filtered.isEmpty)
                  EmptyState(message: l10n.calendarEmpty)
                else
                  for (final item in filtered) ...[
                    AppCard(
                      onPressed: item.isBooking && widget.onOpenBooking != null
                          ? () => widget.onOpenBooking!(item.id)
                          : null,
                      child: Row(
                        children: [
                          Text(
                            _formatLocalTime(item),
                            style: textTheme.labelLarge,
                          ),
                          const SizedBox(width: BeautySpacing.space12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(item.title, style: textTheme.titleSmall),
                                DecoratedBox(
                                  decoration: BoxDecoration(
                                    color: _sourceColor(colors, item.source),
                                    borderRadius: BeautyRadii.pill,
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: BeautySpacing.space8,
                                      vertical: 2,
                                    ),
                                    child: Text(
                                      calendarSourceLabelAr(item.source),
                                      style: textTheme.labelSmall,
                                    ),
                                  ),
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
            );
          },
        ),
      ),
    );
  }
}
