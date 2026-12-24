import 'package:beauty/core/flags/feature_flags.dart';
import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/app_toast.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/referrals/domain/referral_models.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Flag-gated Referral / ambassador program screen (`verified_referral_program`, default OFF).
class ReferralProgramScreen extends ConsumerStatefulWidget {
  const ReferralProgramScreen({this.onBack, super.key});

  final VoidCallback? onBack;

  @override
  ConsumerState<ReferralProgramScreen> createState() =>
      _ReferralProgramScreenState();
}

class _ReferralProgramScreenState extends ConsumerState<ReferralProgramScreen> {
  bool? _acceptedOverride;

  @override
  Widget build(BuildContext context) {
    final enabled = ref
        .watch(featureFlagsProvider)
        .value
        .isEnabled('verified_referral_program');
    if (!enabled) {
      return Scaffold(
        appBar: AppTopBar(title: 'برنامج الإحالات', onBack: widget.onBack),
        body: const SafeArea(
          top: false,
          child: EmptyState(message: 'برنامج الإحالات غير مفعّل حاليًا.'),
        ),
      );
    }

    final state = ref.watch(referralProgramProvider);
    final accepted = _acceptedOverride ?? state.termsAccepted;
    final effective = state.copyWith(termsAccepted: accepted);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppBar(title: const Text('برنامج الإحالات')),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.all(BeautySpacing.gutter),
          children: [
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'قواعد الإحالة ومكافحة الاحتيال',
                    style: textTheme.titleMedium,
                  ),
                  const SizedBox(height: BeautySpacing.space8),
                  Text(
                    'الحد الأقصى للمكافآت: ${effective.usedCount}/${effective.maxRewards}. يُحظر استخدام الإحالة الذاتية أو الحسابات المكررة.',
                    style: textTheme.bodySmall,
                  ),
                  const SizedBox(height: BeautySpacing.space12),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: accepted,
                    title: const Text('أوافق على شروط برنامج الإحالات'),
                    onChanged: (v) =>
                        setState(() => _acceptedOverride = v ?? false),
                  ),
                  const SizedBox(height: BeautySpacing.space8),
                  Text(
                    effective.referralCode.isEmpty
                        ? 'لم يُصدر كود إحالة بعد.'
                        : 'كودكِ: ${effective.referralCode}',
                    style: textTheme.titleSmall,
                  ),
                  if (effective.isLimitReached) ...[
                    const SizedBox(height: BeautySpacing.space4),
                    Text(
                      'تم الوصول للحد الأقصى لمكافآت الإحالة.',
                      style: textTheme.bodySmall,
                    ),
                  ],
                  const SizedBox(height: BeautySpacing.space12),
                  AppButton(
                    label: 'نسخ كود الإحالة',
                    onPressed: effective.canShare
                        ? () async {
                            await Clipboard.setData(
                              ClipboardData(text: effective.referralCode),
                            );
                            if (!context.mounted) return;
                            AppToast.show(context, 'تم نسخ كود الإحالة.');
                          }
                        : null,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
