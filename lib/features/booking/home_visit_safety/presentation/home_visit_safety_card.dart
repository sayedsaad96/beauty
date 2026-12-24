import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/booking/home_visit_safety/data/home_visit_repository.dart';
import 'package:beauty/features/legal/domain/legal_document.dart';
import 'package:beauty/features/legal/presentation/legal_document_sheet.dart';
import 'package:beauty/features/safety/presentation/report_sheet.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

class HomeVisitSafetyCard extends ConsumerStatefulWidget {
  const HomeVisitSafetyCard({
    required this.bookingId,
    required this.isBusiness,
    this.areaLabel,
    this.timeWindowLabel,
    this.onShareText,
    super.key,
  });

  final String bookingId;
  final bool isBusiness;
  final String? areaLabel;
  final String? timeWindowLabel;
  final Future<void> Function(String text)? onShareText;

  @override
  ConsumerState<HomeVisitSafetyCard> createState() =>
      _HomeVisitSafetyCardState();
}

class _HomeVisitSafetyCardState extends ConsumerState<HomeVisitSafetyCard> {
  HomeVisitCardData? _card;

  @override
  void initState() {
    super.initState();
    if (widget.isBusiness) _load();
  }

  Future<void> _load() async {
    try {
      final card = await ref
          .read(homeVisitRepositoryProvider)
          .fetchCard(widget.bookingId);
      if (mounted) setState(() => _card = card);
    } catch (_) {
      // Card gracefully omits server address when unavailable.
    }
  }

  Future<void> _shareVisit(AppLocalizations l10n) async {
    final startText =
        _card?.scheduledStartAt?.toLocal().toString().substring(0, 16) ?? '';
    final endText =
        _card?.scheduledEndAt?.toLocal().toString().substring(11, 16) ?? '';
    final window =
        widget.timeWindowLabel ??
        (startText.isNotEmpty ? '$startText - $endText' : '-');
    final area = widget.areaLabel ?? _card?.areaId ?? '-';
    final text = l10n.homeVisitShareTemplate(window, area);
    if (widget.onShareText != null) {
      await widget.onShareText!(text);
      return;
    }
    await SharePlus.instance.share(ShareParams(text: text));
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = BeautyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.homeVisitSafetyTitle, style: textTheme.titleMedium),
          const SizedBox(height: BeautySpacing.space8),
          if (widget.isBusiness) ...[
            if (_card?.canRevealAddress == true) ...[
              Text(_card!.addressText!, style: textTheme.bodyMedium),
              if (_card!.addressNotes != null &&
                  _card!.addressNotes!.trim().isNotEmpty)
                Text(_card!.addressNotes!, style: textTheme.bodySmall),
            ] else
              Text(
                l10n.homeVisitAddressPendingNote,
                style: textTheme.bodySmall?.copyWith(color: colors.warning),
              ),
            const SizedBox(height: BeautySpacing.space8),
          ],
          Text(l10n.homeVisitWithdrawalGuidance, style: textTheme.bodySmall),
          const SizedBox(height: BeautySpacing.space12),
          AppButton(
            label: l10n.homeVisitShareTrustedCta,
            variant: AppButtonVariant.outline,
            size: AppButtonSize.sm,
            onPressed: () => _shareVisit(l10n),
          ),
          const SizedBox(height: BeautySpacing.space8),
          AppButton(
            label: l10n.homeVisitReportShortcutCta,
            variant: AppButtonVariant.destructive,
            size: AppButtonSize.sm,
            onPressed: () => ReportSheet.show(
              context,
              targetType: 'BOOKING',
              targetId: widget.bookingId,
              initialReasonCode: 'HOME_VISIT_SAFETY',
            ),
          ),
          const SizedBox(height: BeautySpacing.space8),
          AppButton(
            label: l10n.homeVisitLegalDocCta,
            variant: AppButtonVariant.ghost,
            size: AppButtonSize.sm,
            onPressed: () => LegalDocumentSheet.show(
              context,
              docType: LegalDocType.homeVisitSafety,
            ),
          ),
        ],
      ),
    );
  }
}
