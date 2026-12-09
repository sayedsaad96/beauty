import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/app_toast.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/form_fields.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/account/data/account_repository.dart';
import 'package:beauty/features/account/domain/account_models.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

class EditProfileScreen extends ConsumerStatefulWidget {
  const EditProfileScreen({this.onBack, super.key});

  final VoidCallback? onBack;

  @override
  ConsumerState<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends ConsumerState<EditProfileScreen> {
  final _nameController = TextEditingController();
  final _uuid = const Uuid();

  AsyncViewStatus _status = AsyncViewStatus.loading;
  AccountProfile? _profile;
  bool _saving = false;
  String? _nameError;
  String? _submitError;
  bool _offline = false;
  late String _intentId = _uuid.v4();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _status = AsyncViewStatus.loading;
      _submitError = null;
      _offline = false;
    });
    try {
      final profile = await ref.read(accountRepositoryProvider).fetchProfile();
      if (!mounted) return;
      _nameController.text = profile.displayName?.trim() ?? '';
      setState(() {
        _profile = profile;
        _status = AsyncViewStatus.data;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _status = AsyncViewStatus.error);
    }
  }

  Future<void> _save() async {
    final l10n = AppLocalizations.of(context)!;
    final trimmed = _nameController.text.trim();
    if (trimmed.length < 2 || trimmed.length > 60) {
      setState(() => _nameError = l10n.onboardingNameInvalid);
      return;
    }
    final profile = _profile;
    if (profile == null || _saving) return;

    setState(() {
      _saving = true;
      _nameError = null;
      _submitError = null;
      _offline = false;
    });

    final result = await ref
        .read(accountRepositoryProvider)
        .updateDisplayName(
          displayName: trimmed,
          intentId: _intentId,
          expectedVersion: profile.version,
        );
    if (!mounted) return;

    if (!result.isSuccess) {
      final err = result.error!;
      setState(() {
        _saving = false;
        _offline = err.code == 'TRANSPORT_FAILURE';
        if (err.code == 'VERSION_CONFLICT') {
          _submitError = l10n.accountEditProfileConflict;
        } else if (err.code == 'VALIDATION_ERROR') {
          _nameError = l10n.onboardingNameInvalid;
        } else {
          _submitError = l10n.onboardingSaveFailed;
        }
      });
      return;
    }

    _intentId = _uuid.v4();
    setState(() {
      _saving = false;
      _profile = profile.copyWith(displayName: trimmed, version: result.value);
    });
    AppToast.show(
      context,
      l10n.accountEditProfileSaved,
      tone: AppToastTone.success,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = BeautyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppTopBar(
        title: l10n.accountEditProfileTitle,
        backLabel: l10n.designBack,
        onBack: widget.onBack,
      ),
      body: SafeArea(
        top: false,
        child: AsyncStateView<AccountProfile>(
          status: _status,
          data: _profile,
          onRetry: _load,
          dataBuilder: (context, profile) => SingleChildScrollView(
            padding: const EdgeInsets.all(BeautySpacing.gutter),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_offline) ...[
                  OfflineBanner(onReconnect: _save),
                  const SizedBox(height: BeautySpacing.space16),
                ] else if (_submitError != null) ...[
                  Semantics(
                    liveRegion: true,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: colors.dangerContainer,
                        borderRadius: BeautyRadii.md,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(BeautySpacing.space12),
                        child: Text(
                          _submitError!,
                          style: textTheme.bodyMedium?.copyWith(
                            color: colors.danger,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: BeautySpacing.space16),
                ],
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        l10n.accountEditProfileSubtitle,
                        style: textTheme.bodyMedium?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: BeautySpacing.space20),
                      AppTextField(
                        label: l10n.onboardingNameLabel,
                        controller: _nameController,
                        helperText: l10n.onboardingNameHelper,
                        errorText: _nameError,
                        enabled: !_saving,
                        autofillHints: const [AutofillHints.name],
                        onChanged: (_) {
                          _intentId = _uuid.v4();
                          if (_nameError != null) {
                            setState(() => _nameError = null);
                          }
                        },
                      ),
                      const SizedBox(height: BeautySpacing.space20),
                      AppButton(
                        label: l10n.designSave,
                        loading: _saving,
                        onPressed: _saving ? null : _save,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
