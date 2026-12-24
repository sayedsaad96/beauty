import 'package:beauty/core/command/command_error.dart';
import 'package:beauty/core/result.dart';
import 'package:beauty/core/supabase/supabase_provider.dart';
import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/form_fields.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

abstract interface class FounderInviteGateway {
  Future<Result<String, CommandError>> claimInvite({
    required String code,
    required String targetRole,
    required String intentId,
  });
}

final founderInviteGatewayProvider = Provider<FounderInviteGateway>(
  (ref) => _CommandFounderInviteGateway(ref),
);

final class _CommandFounderInviteGateway implements FounderInviteGateway {
  const _CommandFounderInviteGateway(this._ref);
  final Ref _ref;

  @override
  Future<Result<String, CommandError>> claimInvite({
    required String code,
    required String targetRole,
    required String intentId,
  }) async {
    final result = await _ref.read(commandClientProvider).send(
      'founder.claimInvite',
      {'code': code.trim(), 'target_role': targetRole},
      intentId: intentId,
    );
    if (!result.isSuccess) return Result.failure(result.error!);
    return Result.success(result.value!.entityId);
  }
}

class FounderCodeSheet extends ConsumerStatefulWidget {
  const FounderCodeSheet({
    required this.targetRole,
    this.initialCode,
    this.onClaimed,
    super.key,
  });

  final String targetRole;
  final String? initialCode;
  final ValueChanged<String>? onClaimed;

  @override
  ConsumerState<FounderCodeSheet> createState() => _FounderCodeSheetState();
}

class _FounderCodeSheetState extends ConsumerState<FounderCodeSheet> {
  static final _hex32 = RegExp(r'^[0-9A-Fa-f]{32}$');
  late final _controller = TextEditingController(
    text: widget.initialCode ?? '',
  );
  final _uuid = const Uuid();
  late String _intentId = _uuid.v4();
  bool _submitting = false;
  String? _error;
  bool _success = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context)!;
    final code = _controller.text.trim();
    if (!_hex32.hasMatch(code)) {
      setState(() => _error = l10n.founderCodeInvalid);
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    final result = await ref
        .read(founderInviteGatewayProvider)
        .claimInvite(
          code: code,
          targetRole: widget.targetRole,
          intentId: _intentId,
        );
    if (!mounted) return;
    if (!result.isSuccess) {
      setState(() {
        _submitting = false;
        _error = l10n.founderCodeClaimFailed;
      });
      return;
    }
    setState(() {
      _submitting = false;
      _success = true;
    });
    widget.onClaimed?.call(result.value!);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = BeautyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Padding(
      padding: EdgeInsets.fromLTRB(
        BeautySpacing.gutter,
        BeautySpacing.space16,
        BeautySpacing.gutter,
        BeautySpacing.space24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(l10n.founderCodeTitle, style: textTheme.titleLarge),
          const SizedBox(height: BeautySpacing.space8),
          Text(
            l10n.founderCodeSubtitle,
            style: textTheme.bodyMedium?.copyWith(
              color: colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: BeautySpacing.space16),
          if (_success)
            DecoratedBox(
              decoration: BoxDecoration(
                color: colors.surfaceAccent,
                borderRadius: BeautyRadii.md,
              ),
              child: Padding(
                padding: const EdgeInsets.all(BeautySpacing.space12),
                child: Text(l10n.founderCodeClaimSuccess),
              ),
            )
          else ...[
            AppTextField(
              label: l10n.founderCodeFieldLabel,
              controller: _controller,
              enabled: !_submitting,
              textDirection: TextDirection.ltr,
              errorText: _error,
              onChanged: (_) {
                _intentId = _uuid.v4();
                if (_error != null) setState(() => _error = null);
              },
            ),
            const SizedBox(height: BeautySpacing.space16),
            AppButton(
              label: l10n.founderCodeClaimCta,
              loading: _submitting,
              onPressed: _submitting ? null : _submit,
            ),
          ],
        ],
      ),
    );
  }
}
