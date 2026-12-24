import 'package:beauty/core/flags/feature_flags.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/follow/domain/follow_models.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

/// Flag-gated Weekly Digest preferences section (`follow_and_digest`, default OFF).
/// Hidden completely when the flag is disabled so P0 preferences screen stays unchanged.
class WeeklyDigestSection extends ConsumerWidget {
  const WeeklyDigestSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    bool enabled;
    try {
      enabled = ref
          .watch(featureFlagsProvider)
          .value
          .isEnabled('follow_and_digest');
    } catch (_) {
      enabled = false;
    }
    if (!enabled) return const SizedBox.shrink();

    final prefs = ref.watch(weeklyDigestPreferencesProvider);
    return Padding(
      padding: const EdgeInsets.only(top: BeautySpacing.space12),
      child: AppCard(
        child: SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('الملخص الأسبوعي للمتابَعات'),
          subtitle: Text(
            'اختياري — يحترم ساعات الهدوء وحد الإرسال الأسبوعي (${prefs.maxPerWeek}/أسبوع) ولا يعرض دليل الموديلز للعميلات.',
          ),
          value: prefs.optIn,
          onChanged: (v) =>
              ref.read(weeklyDigestPreferencesProvider.notifier).setOptIn(v),
        ),
      ),
    );
  }
}
