import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/app_toast.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/account/preferences/data/preferences_repository.dart';
import 'package:beauty/features/follow/presentation/weekly_digest_section.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

class PreferencesScreen extends ConsumerStatefulWidget {
  const PreferencesScreen({this.onBack, super.key});

  final VoidCallback? onBack;

  @override
  ConsumerState<PreferencesScreen> createState() => _PreferencesScreenState();
}

class _PreferencesScreenState extends ConsumerState<PreferencesScreen> {
  final _uuid = const Uuid();
  final _capCtrl = TextEditingController();

  AsyncViewStatus _status = AsyncViewStatus.loading;
  EngagementPreferencesData? _initial;
  bool _collab = true;
  bool _rebook = false;
  bool _marketing = false;
  bool _quietHours = false;
  bool _analytics = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _capCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _status = AsyncViewStatus.loading);
    try {
      final data = await ref
          .read(preferencesRepositoryProvider)
          .fetchPreferences();
      if (!mounted) return;
      _capCtrl.text = data.weeklyMarketingCap?.toString() ?? '';
      setState(() {
        _initial = data;
        _collab = data.collaborationOperational;
        _rebook = data.rebookRemindersOptIn;
        _marketing = data.marketingOptIn;
        _quietHours = data.quietHoursEnabled;
        _analytics = data.analyticsEnabled;
        _status = AsyncViewStatus.data;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _status = AsyncViewStatus.error);
    }
  }

  Future<void> _save(EngagementPreferencesData current) async {
    if (_saving) return;
    final l10n = AppLocalizations.of(context)!;
    if (_analytics &&
        current.privacyDocId == null &&
        !current.analyticsEnabled) {
      AppToast.show(
        context,
        l10n.preferencesPrivacyDocUnavailable,
        tone: AppToastTone.danger,
      );
      return;
    }
    setState(() => _saving = true);
    final cap = int.tryParse(_capCtrl.text.trim());
    final res = await ref
        .read(preferencesRepositoryProvider)
        .updatePreferences(
          data: EngagementPreferencesData(
            version: current.version,
            collaborationOperational: _collab,
            rebookRemindersOptIn: _rebook,
            marketingOptIn: _marketing,
            quietHoursStart: _quietHours
                ? (current.quietHoursStart ?? '22:00')
                : null,
            quietHoursEnd: _quietHours
                ? (current.quietHoursEnd ?? '08:00')
                : null,
            weeklyMarketingCap: cap,
            analyticsEnabled: _analytics,
            privacyDocId: current.privacyDocId,
            privacyDocLoadFailed: current.privacyDocLoadFailed,
          ),
          intentId: _uuid.v4(),
        );
    if (!mounted) return;
    setState(() => _saving = false);
    if (res.isSuccess) {
      AppToast.show(
        context,
        l10n.preferencesSavedToast,
        tone: AppToastTone.success,
      );
      await _load();
    } else {
      AppToast.show(context, res.error!.messageKey, tone: AppToastTone.danger);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      appBar: AppTopBar(title: l10n.preferencesTitle, onBack: widget.onBack),
      body: SafeArea(
        top: false,
        child: AsyncStateView<EngagementPreferencesData>(
          status: _status,
          data: _initial,
          onRetry: _load,
          dataBuilder: (context, current) => ListView(
            padding: const EdgeInsets.all(BeautySpacing.gutter),
            children: [
              AppCard(
                child: Column(
                  children: [
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(l10n.preferencesBookingLocked),
                      subtitle: Text(l10n.preferencesLockedNote),
                      value: true,
                      onChanged: null,
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(l10n.preferencesSafetyLocked),
                      subtitle: Text(l10n.preferencesLockedNote),
                      value: true,
                      onChanged: null,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: BeautySpacing.space12),
              AppCard(
                child: Column(
                  children: [
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(l10n.preferencesCollabToggle),
                      value: _collab,
                      onChanged: (v) => setState(() => _collab = v),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(l10n.preferencesRebookToggle),
                      value: _rebook,
                      onChanged: (v) => setState(() => _rebook = v),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(l10n.preferencesMarketingToggle),
                      subtitle: Text(l10n.preferencesMarketingNotSentNote),
                      value: _marketing,
                      onChanged: (v) => setState(() => _marketing = v),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(l10n.preferencesQuietHoursEnabled),
                      value: _quietHours,
                      onChanged: (v) => setState(() => _quietHours = v),
                    ),
                    TextField(
                      controller: _capCtrl,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: l10n.preferencesWeeklyCapLabel,
                      ),
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(l10n.preferencesAnalyticsToggle),
                      subtitle: current.privacyDocLoadFailed
                          ? Text(l10n.preferencesPrivacyDocUnavailable)
                          : null,
                      value: _analytics,
                      onChanged: (v) => setState(() => _analytics = v),
                    ),
                  ],
                ),
              ),
              const WeeklyDigestSection(),
              const SizedBox(height: BeautySpacing.space16),
              AppButton(
                label: l10n.designSave,
                loading: _saving,
                onPressed: () => _save(current),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
