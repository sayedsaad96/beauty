import 'package:beauty/core/flags/feature_flags.dart';
import 'package:beauty/core/format/money.dart';
import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/app_toast.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/commission/data/commission_repository.dart';
import 'package:beauty/features/commission/domain/commission_eligibility.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

/// Flag-gated Commission ledger & dispute screen (`MARKETPLACE_COMMISSION`,
/// default OFF · OD-14). Never counts GMV as platform revenue.
class CommissionLedgerScreen extends ConsumerWidget {
  const CommissionLedgerScreen({this.onDisputeEntry, this.onBack, super.key});

  final ValueChanged<CommissionEntry>? onDisputeEntry;
  final VoidCallback? onBack;

  Future<void> _openDisputeDialog(
    BuildContext context,
    WidgetRef ref,
    CommissionEntry entry,
  ) async {
    final reason = await showDialog<String>(
      context: context,
      builder: (_) => const _DisputeReasonDialog(),
    );
    if (reason == null || reason.trim().isEmpty || !context.mounted) return;
    final repo = ref.read(commissionRepositoryProvider);
    if (repo == null) {
      AppToast.show(
        context,
        'خدمة الاعتراض على العمولة غير متاحة حاليًا.',
        tone: AppToastTone.danger,
      );
      return;
    }
    final res = await repo.openDispute(
      ledgerId: entry.id,
      reasonText: reason,
      intentId: const Uuid().v4(),
    );
    if (!context.mounted) return;
    if (res.isSuccess) {
      AppToast.show(
        context,
        'تم تسجيل الاعتراض وإحالته للمراجعة.',
        tone: AppToastTone.success,
      );
      ref.invalidate(commissionEntriesAsyncProvider);
    } else {
      AppToast.show(
        context,
        'تعذّر إرسال الاعتراض (${res.error?.code ?? 'ERROR'}).',
        tone: AppToastTone.danger,
      );
    }
  }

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

    final directEntries = ref.watch(commissionEntriesProvider);
    final colors = BeautyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;

    if (directEntries.isNotEmpty) {
      return _buildBody(context, ref, directEntries, colors, textTheme);
    }

    final asyncEntries = ref.watch(commissionEntriesAsyncProvider);
    final status = asyncEntries.isLoading
        ? AsyncViewStatus.loading
        : asyncEntries.hasError
        ? AsyncViewStatus.error
        : AsyncViewStatus.data;

    return Scaffold(
      appBar: AppTopBar(title: 'دفتر العمولات', onBack: onBack),
      body: SafeArea(
        top: false,
        child: AsyncStateView<List<CommissionEntry>>(
          status: status,
          data: asyncEntries.value ?? const [],
          onRetry: () => ref.invalidate(commissionEntriesAsyncProvider),
          dataBuilder: (context, entries) =>
              _buildList(context, ref, entries, colors, textTheme),
        ),
      ),
    );
  }

  Widget _buildBody(
    BuildContext context,
    WidgetRef ref,
    List<CommissionEntry> entries,
    BeautyTokens colors,
    TextTheme textTheme,
  ) => Scaffold(
    appBar: AppTopBar(title: 'دفتر العمولات', onBack: onBack),
    body: SafeArea(
      top: false,
      child: _buildList(context, ref, entries, colors, textTheme),
    ),
  );

  Widget _buildList(
    BuildContext context,
    WidgetRef ref,
    List<CommissionEntry> entries,
    BeautyTokens colors,
    TextTheme textTheme,
  ) => ListView(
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
                if (entry.feeAmountEgp != null) ...[
                  const SizedBox(height: BeautySpacing.space4),
                  Text(
                    'قيمة العمولة: ${formatEgp((entry.feeAmountEgp! * 100).round())}',
                    style: textTheme.bodySmall,
                  ),
                ],
                const SizedBox(height: BeautySpacing.space4),
                Text(
                  entry.disputed
                      ? 'قيد محل اعتراض'
                      : entry.eligible
                      ? 'مؤهّل للعمولة'
                      : 'بدون عمولة',
                  style: textTheme.labelMedium,
                ),
                if (entry.eligible && !entry.disputed) ...[
                  const SizedBox(height: BeautySpacing.space8),
                  AppButton(
                    label: 'اعتراض على القيد',
                    variant: AppButtonVariant.outline,
                    size: AppButtonSize.sm,
                    onPressed: onDisputeEntry != null
                        ? () => onDisputeEntry!(entry)
                        : () => _openDisputeDialog(context, ref, entry),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: BeautySpacing.space12),
        ],
    ],
  );
}

class _DisputeReasonDialog extends StatefulWidget {
  const _DisputeReasonDialog();

  @override
  State<_DisputeReasonDialog> createState() => _DisputeReasonDialogState();
}

class _DisputeReasonDialogState extends State<_DisputeReasonDialog> {
  final _ctrl = TextEditingController();

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('اعتراض على قيد العمولة'),
    content: TextField(
      controller: _ctrl,
      maxLength: 500,
      maxLines: 3,
      decoration: const InputDecoration(labelText: 'سبب الاعتراض'),
      onChanged: (_) => setState(() {}),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('إلغاء'),
      ),
      TextButton(
        onPressed: _ctrl.text.trim().isEmpty
            ? null
            : () => Navigator.of(context).pop(_ctrl.text.trim()),
        child: const Text('إرسال الاعتراض'),
      ),
    ],
  );
}
