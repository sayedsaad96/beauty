import 'package:beauty/core/flags/feature_flags.dart';
import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/commission/domain/commission_eligibility.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Flag-gated Commission ledger & dispute UI shell (`MARKETPLACE_COMMISSION`,
/// default OFF · OD-14). Never counts GMV as platform revenue.
class CommissionLedgerScreen extends ConsumerWidget {
  const CommissionLedgerScreen({this.onDisputeEntry, this.onBack, super.key});

  final ValueChanged<CommissionEntry>? onDisputeEntry;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    bool enabled;
    try {
      enabled = ref
          .watch(featureFlagsProvider)
          .value
          .isEnabled('MARKETPLACE_COMMISSION');
    } catch (_) {
      enabled = false;
    }

    if (!enabled) {
      return Scaffold(
        appBar: AppTopBar(title: 'دفتر العمولات', onBack: onBack),
        body: const SafeArea(
          top: false,
          child: EmptyState(
            message: 'دفتر العمولات معطّل افتراضيًا بانتظار اعتماد القرار (OD-14). لا تُحتسب أي عمولة حاليًا.',
          ),
        ),
      );
    }

    final entries = ref.watch(commissionEntriesProvider);
    final colors = BeautyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppTopBar(title: 'دفتر العمولات', onBack: onBack),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.all(BeautySpacing.gutter),
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: colors.surfaceMuted,
                borderRadius: BeautyRadii.md,
              ),
              child: Padding(
                padding: const EdgeInsets.all(BeautySpacing.space12),
                child: Text(
                  'لا يُحتسب إجمالي قيمة الحجوزات كإيرادات للمنصة. تنطبق الأهلية فقط على حجوزات السوق الجديدة ذات الإسناد المتوسط/العالي ومع سياسة عمولة مقبولة.',
                  style: textTheme.bodySmall,
                ),
              ),
            ),
            const SizedBox(height: BeautySpacing.space16),
            if (entries.isEmpty)
              const EmptyState(message: 'لا توجد قيود عمولة مسجّلة.')
            else
              for (final entry in entries) ...[
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(entry.bookingCode, style: textTheme.titleSmall),
                      const SizedBox(height: BeautySpacing.space4),
                      Text(
                        '${entry.bookingOrigin} · ${entry.customerRelationship} · ${entry.attributionConfidence}',
                        style: textTheme.bodySmall,
                      ),
                      const SizedBox(height: BeautySpacing.space4),
                      Text(
                        entry.eligible ? 'مؤهّل للعمولة' : 'بدون عمولة',
                        style: textTheme.labelMedium,
                      ),
                      if (entry.eligible && !entry.disputed) ...[
                        const SizedBox(height: BeautySpacing.space8),
                        AppButton(
                          label: 'اعتراض على القيد',
                          variant: AppButtonVariant.outline,
                          size: AppButtonSize.sm,
                          onPressed: onDisputeEntry == null
                              ? null
                              : () => onDisputeEntry!(entry),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: BeautySpacing.space12),
              ],
          ],
        ),
      ),
    );
  }
}
