import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/app_toast.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/patterns/async_state_view.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/team/data/team_repository.dart';
import 'package:beauty/features/team/domain/team_models.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:uuid/uuid.dart';

class TeamScreen extends ConsumerStatefulWidget {
  const TeamScreen({required this.brandId, this.onBack, super.key});

  final String brandId;
  final VoidCallback? onBack;

  @override
  ConsumerState<TeamScreen> createState() => _TeamScreenState();
}

class _TeamScreenState extends ConsumerState<TeamScreen> {
  final _uuid = const Uuid();
  AsyncViewStatus _status = AsyncViewStatus.loading;
  TeamOverview? _overview;
  bool _busy = false;
  String? _error;
  String? _inviteUrl;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _status = AsyncViewStatus.loading;
      _error = null;
    });
    try {
      final data = await ref
          .read(teamRepositoryProvider)
          .fetchTeam(widget.brandId);
      if (!mounted) return;
      if (!data.isOwner) {
        setState(() {
          _overview = data;
          _status = AsyncViewStatus.forbidden;
        });
        return;
      }
      setState(() {
        _overview = data;
        _status = AsyncViewStatus.data;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _status = AsyncViewStatus.error);
    }
  }

  Future<void> _createInvite() async {
    if (_busy) return;
    final l10n = AppLocalizations.of(context)!;
    setState(() {
      _busy = true;
      _error = null;
    });
    final res = await ref
        .read(teamRepositoryProvider)
        .inviteMember(brandId: widget.brandId, intentId: _uuid.v4());
    if (!mounted) return;
    setState(() => _busy = false);
    if (!res.isSuccess) {
      setState(() {
        _error = res.error!.code == 'QUOTA_EXCEEDED'
            ? l10n.teamQuotaExceeded
            : res.error!.code;
      });
      return;
    }
    setState(() => _inviteUrl = res.value);
    await _load();
  }

  Future<void> _copyInvite(String url) async {
    final l10n = AppLocalizations.of(context)!;
    await Clipboard.setData(ClipboardData(text: url));
    if (!mounted) return;
    AppToast.show(context, l10n.teamInviteCopied, tone: AppToastTone.success);
  }

  Future<void> _shareInvite(String url) async {
    await SharePlus.instance.share(ShareParams(text: url));
  }

  Future<void> _openPermissions(
    TeamMemberItem member,
    Map<String, String> branches,
  ) async {
    if (branches.isEmpty) return;
    final l10n = AppLocalizations.of(context)!;
    final result = await showDialog<_MemberAccessDraft>(
      context: context,
      builder: (_) =>
          _PermissionMatrixDialog(member: member, branches: branches),
    );
    if (result == null || !mounted) return;
    final res = await ref
        .read(teamRepositoryProvider)
        .setMemberAccess(
          brandId: widget.brandId,
          membershipId: member.membershipId,
          branchId: result.branchId,
          permissions: result.permissions.toList()..sort(),
          intentId: _uuid.v4(),
        );
    if (!mounted) return;
    if (!res.isSuccess) {
      setState(() => _error = res.error!.code);
      return;
    }
    AppToast.show(
      context,
      l10n.teamPermissionsSaved,
      tone: AppToastTone.success,
    );
    await _load();
  }

  Future<void> _revokeMember(TeamMemberItem member) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(l10n.teamRevokeConfirmTitle),
        content: Text(l10n.teamRevokeConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(l10n.designCancel),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(l10n.teamRevokeCta),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final res = await ref
        .read(teamRepositoryProvider)
        .revokeMember(
          brandId: widget.brandId,
          membershipId: member.membershipId,
          intentId: _uuid.v4(),
        );
    if (!mounted) return;
    if (!res.isSuccess) {
      setState(() => _error = res.error!.code);
      return;
    }
    AppToast.show(context, l10n.teamRevokedToast, tone: AppToastTone.success);
    await _load();
  }

  String _roleLabel(AppLocalizations l10n, TeamMemberItem m) =>
      m.isOwner ? l10n.teamRoleOwner : l10n.teamRoleManager;

  String _statusLabel(AppLocalizations l10n, TeamMemberItem m) =>
      switch (m.status) {
        'ACTIVE' => l10n.teamStatusActive,
        'INVITED' => l10n.teamStatusInvited,
        'REVOKED' => l10n.teamStatusRevoked,
        _ => m.status,
      };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = BeautyTokens.of(context);
    return Scaffold(
      appBar: AppTopBar(
        title: l10n.teamTitle,
        backLabel: widget.onBack == null ? null : l10n.designBack,
        onBack: widget.onBack,
      ),
      body: SafeArea(
        top: false,
        child: AsyncStateView<TeamOverview>(
          status: _status,
          data: _overview,
          onRetry: _load,
          dataBuilder: (context, overview) => ListView(
            padding: const EdgeInsets.all(BeautySpacing.gutter),
            children: [
              Text(
                l10n.teamInviteNote,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: colors.onSurfaceVariant),
              ),
              const SizedBox(height: BeautySpacing.space12),
              if (_error != null) ...[
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.dangerContainer,
                    borderRadius: BeautyRadii.md,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.all(BeautySpacing.space12),
                    child: Text(
                      _error!,
                      style: TextStyle(color: colors.danger),
                    ),
                  ),
                ),
                const SizedBox(height: BeautySpacing.space12),
              ],
              AppButton(
                label: l10n.teamInviteCta,
                loading: _busy,
                onPressed: _createInvite,
              ),
              if (_inviteUrl != null && _inviteUrl!.isNotEmpty) ...[
                const SizedBox(height: BeautySpacing.space12),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        l10n.teamInviteReadyTitle,
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                      const SizedBox(height: BeautySpacing.space8),
                      SelectableText(_inviteUrl!),
                      const SizedBox(height: BeautySpacing.space8),
                      Row(
                        children: [
                          Expanded(
                            child: AppButton(
                              label: l10n.teamInviteCopyCta,
                              variant: AppButtonVariant.outline,
                              onPressed: () => _copyInvite(_inviteUrl!),
                            ),
                          ),
                          const SizedBox(width: BeautySpacing.space8),
                          Expanded(
                            child: AppButton(
                              label: l10n.teamInviteShareCta,
                              onPressed: () => _shareInvite(_inviteUrl!),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: BeautySpacing.space16),
              if (overview.members.isEmpty)
                Text(l10n.teamEmptyState)
              else
                for (final member in overview.members) ...[
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              _roleLabel(l10n, member),
                              style: Theme.of(context).textTheme.titleMedium,
                            ),
                            DecoratedBox(
                              decoration: BoxDecoration(
                                color: member.isRevoked
                                    ? colors.dangerContainer
                                    : colors.surfaceMuted,
                                borderRadius: BeautyRadii.pill,
                              ),
                              child: Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: BeautySpacing.space8,
                                  vertical: BeautySpacing.space4,
                                ),
                                child: Text(
                                  _statusLabel(l10n, member),
                                  style: Theme.of(context).textTheme.labelSmall,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: BeautySpacing.space4),
                        Text(
                          member.userId,
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: colors.onSurfaceVariant),
                        ),
                        if (!member.isOwner && !member.isRevoked) ...[
                          const SizedBox(height: BeautySpacing.space8),
                          Row(
                            children: [
                              Expanded(
                                child: AppButton(
                                  label: l10n.teamManagePermissions,
                                  variant: AppButtonVariant.outline,
                                  onPressed: overview.branches.isEmpty
                                      ? null
                                      : () => _openPermissions(
                                          member,
                                          overview.branches,
                                        ),
                                ),
                              ),
                              const SizedBox(width: BeautySpacing.space8),
                              Expanded(
                                child: AppButton(
                                  label: l10n.teamRevokeCta,
                                  variant: AppButtonVariant.ghost,
                                  onPressed: () => _revokeMember(member),
                                ),
                              ),
                            ],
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
      ),
    );
  }
}

class _MemberAccessDraft {
  const _MemberAccessDraft({required this.branchId, required this.permissions});

  final String branchId;
  final Set<String> permissions;
}

class _PermissionMatrixDialog extends StatefulWidget {
  const _PermissionMatrixDialog({required this.member, required this.branches});

  final TeamMemberItem member;
  final Map<String, String> branches;

  @override
  State<_PermissionMatrixDialog> createState() =>
      _PermissionMatrixDialogState();
}

class _PermissionMatrixDialogState extends State<_PermissionMatrixDialog> {
  late String _branchId;
  late Set<String> _selected;

  @override
  void initState() {
    super.initState();
    _branchId = widget.branches.keys.first;
    _selected = widget.member.permissionsForBranch(_branchId);
  }

  String _groupTitle(AppLocalizations l10n, String key) => switch (key) {
    'bookings' => l10n.teamGroupBookings,
    'deposits' => l10n.teamGroupDeposits,
    'services' => l10n.teamGroupServices,
    'pricing' => l10n.teamGroupPricing,
    'resources' => l10n.teamGroupResources,
    'media' => l10n.teamGroupMedia,
    'crm' => l10n.teamGroupCrm,
    'reviews' => l10n.teamGroupReviews,
    'collabs' => l10n.teamGroupCollabs,
    _ => key,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return AlertDialog(
      title: Text(l10n.teamManagePermissions),
      content: SizedBox(
        width: double.maxFinite,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              DropdownButtonFormField<String>(
                initialValue: _branchId,
                decoration: InputDecoration(labelText: l10n.teamBranchLabel),
                items: widget.branches.entries
                    .map(
                      (e) =>
                          DropdownMenuItem(value: e.key, child: Text(e.value)),
                    )
                    .toList(),
                onChanged: (value) {
                  if (value == null) return;
                  setState(() {
                    _branchId = value;
                    _selected = widget.member.permissionsForBranch(value);
                  });
                },
              ),
              const SizedBox(height: BeautySpacing.space12),
              for (final group in brandPermissionGroups) ...[
                Text(
                  _groupTitle(l10n, group.key),
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                for (final perm in group.permissions)
                  CheckboxListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    value: _selected.contains(perm),
                    title: Text(perm),
                    onChanged: (checked) {
                      setState(() {
                        if (checked == true) {
                          _selected.add(perm);
                        } else {
                          _selected.remove(perm);
                        }
                      });
                    },
                  ),
              ],
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.designCancel),
        ),
        TextButton(
          onPressed: () => Navigator.of(context).pop(
            _MemberAccessDraft(branchId: _branchId, permissions: _selected),
          ),
          child: Text(l10n.designSave),
        ),
      ],
    );
  }
}
