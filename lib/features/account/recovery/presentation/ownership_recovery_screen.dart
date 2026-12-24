import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/app_toast.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/account/recovery/data/ownership_recovery_repository.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:uuid/uuid.dart';

class OwnershipRecoveryScreen extends ConsumerStatefulWidget {
  const OwnershipRecoveryScreen({this.onBack, super.key});

  final VoidCallback? onBack;

  @override
  ConsumerState<OwnershipRecoveryScreen> createState() =>
      _OwnershipRecoveryScreenState();
}

class _OwnershipRecoveryScreenState
    extends ConsumerState<OwnershipRecoveryScreen> {
  final _uuid = const Uuid();
  final _slugCtrl = TextEditingController();
  final _ownershipCtrl = TextEditingController();
  final _prevControlCtrl = TextEditingController();
  final _additionalCtrl = TextEditingController();
  final _slugPattern = RegExp(r'^[a-z0-9][a-z0-9-]{1,78}[a-z0-9]$');

  List<OwnershipRecoveryItem> _requests = const [];
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _slugCtrl.dispose();
    _ownershipCtrl.dispose();
    _prevControlCtrl.dispose();
    _additionalCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final list = await ref
          .read(ownershipRecoveryRepositoryProvider)
          .fetchMyRequests();
      if (mounted) setState(() => _requests = list);
    } catch (_) {
      // Keep list empty cleanly if not signed in or RLS denies.
    }
  }

  Future<void> _submit() async {
    final l10n = AppLocalizations.of(context)!;
    final slug = _slugCtrl.text.trim().toLowerCase();
    if (!_slugPattern.hasMatch(slug) ||
        _ownershipCtrl.text.trim().length < 3 ||
        _prevControlCtrl.text.trim().length < 3 ||
        _submitting) {
      AppToast.show(
        context,
        l10n.recoveryValidationError,
        tone: AppToastTone.danger,
      );
      return;
    }
    setState(() => _submitting = true);
    final res = await ref
        .read(ownershipRecoveryRepositoryProvider)
        .submitRequest(
          brandSlug: slug,
          ownershipRef: _ownershipCtrl.text,
          previousControlRef: _prevControlCtrl.text,
          additionalRef: _additionalCtrl.text,
          intentId: _uuid.v4(),
        );
    if (!mounted) return;
    setState(() => _submitting = false);
    if (res.isSuccess) {
      AppToast.show(
        context,
        l10n.recoverySubmittedToast,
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
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppTopBar(title: l10n.recoveryTitle, onBack: widget.onBack),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.all(BeautySpacing.gutter),
          children: [
            AppCard(
              child: Text(l10n.recoveryIntro, style: textTheme.bodyMedium),
            ),
            const SizedBox(height: BeautySpacing.space12),
            TextField(
              controller: _slugCtrl,
              decoration: InputDecoration(
                labelText: l10n.recoveryBrandSlugLabel,
              ),
            ),
            const SizedBox(height: BeautySpacing.space12),
            TextField(
              controller: _ownershipCtrl,
              maxLength: 160,
              decoration: InputDecoration(
                labelText: l10n.recoveryEvidenceBrandOwnership,
              ),
            ),
            const SizedBox(height: BeautySpacing.space12),
            TextField(
              controller: _prevControlCtrl,
              maxLength: 160,
              decoration: InputDecoration(
                labelText: l10n.recoveryEvidencePrevControl,
              ),
            ),
            const SizedBox(height: BeautySpacing.space12),
            TextField(
              controller: _additionalCtrl,
              maxLength: 160,
              decoration: InputDecoration(
                labelText: l10n.recoveryEvidenceAdditional,
              ),
            ),
            const SizedBox(height: BeautySpacing.space12),
            AppButton(
              label: l10n.recoverySubmitCta,
              loading: _submitting,
              onPressed: _submit,
            ),
            const SizedBox(height: BeautySpacing.space20),
            Text(l10n.recoveryRequestsHeading, style: textTheme.titleMedium),
            const SizedBox(height: BeautySpacing.space8),
            if (_requests.isEmpty)
              Text(l10n.recoveryNoRequests, style: textTheme.bodySmall)
            else
              for (final r in _requests) ...[
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(r.status, style: textTheme.titleSmall),
                      Text(
                        r.createdAt.toLocal().toString().substring(0, 16),
                        style: textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: BeautySpacing.space8),
              ],
          ],
        ),
      ),
    );
  }
}
