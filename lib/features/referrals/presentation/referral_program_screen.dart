import 'package:beauty/core/flags/feature_flags.dart';
import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/app_toast.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/referrals/data/referral_repository.dart';
import 'package:beauty/features/referrals/domain/referral_models.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

/// Flag-gated Referral / ambassador program screen (`verified_referral_program`, default OFF).
class ReferralProgramScreen extends ConsumerStatefulWidget {
  const ReferralProgramScreen({this.onBack, super.key});

  final VoidCallback? onBack;

  @override
  ConsumerState<ReferralProgramScreen> createState() =>
      _ReferralProgramScreenState();
}

class _ReferralProgramScreenState extends ConsumerState<ReferralProgramScreen> {
  static const _uuid = Uuid();
  final _claimCtrl = TextEditingController();
  bool? _acceptedOverride;
  bool _claiming = false;
  String? _claimMessage;
  bool _claimError = false;

  @override
  void dispose() {
    _claimCtrl.dispose();
    super.dispose();
  }

  String _mapClaimError(String? code) => switch (code) {
    'SELF_REFERRAL_REJECTED' => 'لا يمكن استخدام كود الإحالة الخاص بكِ.',
    'DUPLICATE_DEVICE_REFERRAL' => 'تم استخدام إحالة سابقة من هذا الجهاز.',
    'REFERRAL_REWARD_LIMIT_REACHED' =>
      'تم الوصول للحد الأقصى لمكافآت هذا الكود.',
    'REFERRAL_CODE_NOT_FOUND' => 'كود الإحالة غير صحيح.',
    'FEATURE_DISABLED' => 'برنامج الإحالات غير مفعّل حاليًا.',
    _ => 'تعذّر تسجيل كود الإحالة (${code ?? 'ERROR'}).',
  };

  Future<void> _submitClaim() async {
    final code = _claimCtrl.text.trim();
    if (code.length < 6 || _claiming) return;
    final repo = ref.read(referralRepositoryProvider);
    if (repo == null) {
      setState(() {
        _claimError = true;
        _claimMessage = 'خدمة الإحالات غير متاحة حاليًا.';
      });
      return;
    }
    setState(() {
      _claiming = true;
      _claimMessage = null;
      _claimError = false;
    });
    final fingerprint = await ref.read(referralDeviceFingerprintProvider)();
    final res = await repo.claimReferral(
      code: code,
      deviceFingerprint: fingerprint,
      intentId: _uuid.v4(),
    );
    if (!mounted) return;
    if (res.isSuccess) {
      _claimCtrl.clear();
      setState(() {
        _claiming = false;
        _claimError = false;
        _claimMessage = 'تم تسجيل كود الإحالة بنجاح (${res.value}).';
      });
      ref.invalidate(referralProgramAsyncProvider);
      AppToast.show(context, 'تم تسجيل كود الإحالة بنجاح.');
    } else {
      setState(() {
        _claiming = false;
        _claimError = true;
        _claimMessage = _mapClaimError(res.error?.code);
      });
    }
  }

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

    final providedState = ref.watch(referralProgramProvider);
    final state = providedState.referralCode.isNotEmpty
        ? providedState
        : (ref.watch(referralProgramAsyncProvider).value ?? providedState);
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
            const SizedBox(height: BeautySpacing.space12),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('استخدام كود إحالة', style: textTheme.titleMedium),
                  const SizedBox(height: BeautySpacing.space8),
                  TextField(
                    controller: _claimCtrl,
                    maxLength: 24,
                    decoration: const InputDecoration(labelText: 'كود الإحالة'),
                    onChanged: (_) => setState(() {}),
                  ),
                  if (_claimMessage != null) ...[
                    const SizedBox(height: BeautySpacing.space8),
                    Text(
                      _claimMessage!,
                      style: textTheme.bodySmall?.copyWith(
                        color: _claimError
                            ? Theme.of(context).colorScheme.error
                            : null,
                      ),
                    ),
                  ],
                  const SizedBox(height: BeautySpacing.space8),
                  AppButton(
                    label: _claiming ? 'جارٍ التسجيل...' : 'تطبيق كود الإحالة',
                    variant: AppButtonVariant.outline,
                    onPressed:
                        (_claimCtrl.text.trim().length >= 6 && !_claiming)
                        ? _submitClaim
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
