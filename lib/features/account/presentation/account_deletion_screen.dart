import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/app_toast.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/components/overlays.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/account/data/account_repository.dart';
import 'package:beauty/features/account/domain/account_models.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

class AccountDeletionScreen extends ConsumerStatefulWidget {
  const AccountDeletionScreen({this.onBack, super.key});

  final VoidCallback? onBack;

  @override
  ConsumerState<AccountDeletionScreen> createState() =>
      _AccountDeletionScreenState();
}

class _AccountDeletionScreenState extends ConsumerState<AccountDeletionScreen> {
  final _uuid = const Uuid();
  late final String _intentId = _uuid.v4();

  AsyncViewStatus _status = AsyncViewStatus.loading;
  AccountProfile? _profile;
  bool _submitting = false;
  bool _offline = false;
  String? _submitError;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _status = AsyncViewStatus.loading);
    try {
      final profile = await ref.read(accountRepositoryProvider).fetchProfile();
      if (!mounted) return;
      setState(() {
        _profile = profile;
        _status = AsyncViewStatus.data;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _status = AsyncViewStatus.error);
    }
  }

  Future<void> _requestDeletion() async {
    final profile = _profile;
    if (profile == null || profile.isDeletionPending || _submitting) return;
    final l10n = AppLocalizations.of(context)!;

    final confirmed = await ConfirmDialog.show(
      context,
      title: l10n.accountDeletionConfirmTitle,
      message: l10n.accountDeletionConfirmMessage,
      confirmLabel: l10n.accountDeletionRequestCta,
      cancelLabel: l10n.designCancel,
      destructive: true,
    );
    if (confirmed == null || !mounted) return;

    setState(() {
      _submitting = true;
      _offline = false;
      _submitError = null;
    });

    final result = await ref
        .read(accountRepositoryProvider)
        .requestAccountDeletion(
          intentId: _intentId,
          expectedVersion: profile.version,
        );
    if (!mounted) return;

    if (!result.isSuccess) {
      final err = result.error!;
      if (err.code == 'ILLEGAL_TRANSITION') {
        setState(() {
          _submitting = false;
          _profile = profile.copyWith(accountStatus: 'DELETION_PENDING');
        });
        return;
      }
      setState(() {
        _submitting = false;
        _offline = err.code == 'TRANSPORT_FAILURE';
        _submitError = l10n.onboardingSaveFailed;
      });
      return;
    }

    setState(() {
      _submitting = false;
      _profile = profile.copyWith(
        accountStatus: 'DELETION_PENDING',
        version: result.value,
      );
    });
    AppToast.show(
      context,
      l10n.accountDeletionSubmitted,
      tone: AppToastTone.warning,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = BeautyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppTopBar(
        title: l10n.accountDeletionTitle,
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
                  OfflineBanner(onReconnect: _requestDeletion),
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
                if (profile.isDeletionPending)
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            ExcludeSemantics(
                              child: Icon(
                                LucideIcons.triangleAlert,
                                color: colors.warning,
                              ),
                            ),
                            const SizedBox(width: BeautySpacing.space10),
                            Expanded(
                              child: Text(
                                l10n.accountDeletionPendingTitle,
                                style: textTheme.titleMedium,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: BeautySpacing.space8),
                        Text(
                          l10n.accountDeletionPendingBody,
                          style: textTheme.bodyMedium?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Semantics(
                          header: true,
                          child: Text(
                            l10n.accountDeletionHeading,
                            style: textTheme.titleLarge,
                          ),
                        ),
                        const SizedBox(height: BeautySpacing.space12),
                        for (final item in [
                          l10n.accountDeletionConsequence1,
                          l10n.accountDeletionConsequence2,
                          l10n.accountDeletionConsequence3,
                        ]) ...[
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ExcludeSemantics(
                                child: Icon(
                                  LucideIcons.info,
                                  size: 18,
                                  color: colors.bronzeText,
                                ),
                              ),
                              const SizedBox(width: BeautySpacing.space8),
                              Expanded(
                                child: Text(item, style: textTheme.bodyMedium),
                              ),
                            ],
                          ),
                          const SizedBox(height: BeautySpacing.space10),
                        ],
                        const SizedBox(height: BeautySpacing.space12),
                        AppButton(
                          label: l10n.accountDeletionRequestCta,
                          variant: AppButtonVariant.destructive,
                          loading: _submitting,
                          onPressed: _submitting ? null : _requestDeletion,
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
