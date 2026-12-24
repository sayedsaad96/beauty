import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/app_toast.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/collab_shared/terms_editor/domain/terms_models.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class TermsEditorSheet extends StatefulWidget {
  const TermsEditorSheet({
    required this.initialTerms,
    this.versionNo = 1,
    this.counterpartySigned = false,
    super.key,
  });

  final CollaborationTermsDraft initialTerms;
  final int versionNo;
  final bool counterpartySigned;

  @override
  State<TermsEditorSheet> createState() => _TermsEditorSheetState();
}

class _TermsEditorSheetState extends State<TermsEditorSheet> {
  late String _compType = widget.initialTerms.compensationType;
  late final _amountCtrl = TextEditingController(
    text: widget.initialTerms.amount?.toStringAsFixed(0) ?? '',
  );
  late final _brandRespCtrl = TextEditingController(
    text: widget.initialTerms.brandResponsibilities.join('\n'),
  );
  late final _modelRespCtrl = TextEditingController(
    text: widget.initialTerms.modelResponsibilities.join('\n'),
  );
  late final _newDelivCtrl = TextEditingController();
  late final List<TermsDeliverableEntry> _deliverables = [
    ...widget.initialTerms.deliverables,
  ];
  late final Map<String, bool> _rightsAllowed = {
    for (final s in canonicalRightsScopes)
      s: widget.initialTerms.rights
          .where((r) => r.scope == s)
          .map((r) => r.allowed)
          .fold<bool>(false, (_, v) => v),
  };

  @override
  void dispose() {
    _amountCtrl.dispose();
    _brandRespCtrl.dispose();
    _modelRespCtrl.dispose();
    _newDelivCtrl.dispose();
    super.dispose();
  }

  String _scopeLabel(AppLocalizations l10n, String scope) => switch (scope) {
    'PORTFOLIO' => l10n.termsRightPortfolio,
    'SOCIAL_MEDIA' => l10n.termsRightSocial,
    'PAID_ADVERTISING' => l10n.termsRightPaidAds,
    _ => l10n.termsRightCommercial,
  };

  String? _scopeHint(AppLocalizations l10n, String scope) => switch (scope) {
    'PAID_ADVERTISING' => l10n.termsRightPaidAdsHint,
    'OTHER_COMMERCIAL' => l10n.termsRightCommercialHint,
    _ => null,
  };

  void _addDeliverable() {
    final text = _newDelivCtrl.text.trim();
    if (text.isEmpty) return;
    setState(() {
      _deliverables.add(
        TermsDeliverableEntry(type: text, quantity: 1, owedBy: 'BRAND'),
      );
      _newDelivCtrl.clear();
    });
  }

  void _submit() {
    final l10n = AppLocalizations.of(context)!;
    final parsedAmount = _compType == 'TFP'
        ? null
        : double.tryParse(_amountCtrl.text.trim());
    final draft = CollaborationTermsDraft(
      startsAt: widget.initialTerms.startsAt,
      endsAt: widget.initialTerms.endsAt,
      venueType: widget.initialTerms.venueType,
      venueName: widget.initialTerms.venueName,
      venueAddressText: widget.initialTerms.venueAddressText,
      compensationType: _compType,
      payer: _compType == 'TFP' ? null : 'BRAND',
      payee: _compType == 'TFP' ? null : 'MODEL',
      amount: parsedAmount,
      currency: _compType == 'TFP' ? null : 'EGP',
      deliverables: _deliverables,
      brandResponsibilities: _brandRespCtrl.text.split('\n'),
      modelResponsibilities: _modelRespCtrl.text.split('\n'),
      rights: canonicalRightsScopes
          .map((s) => TermsRightEntry(scope: s, allowed: _rightsAllowed[s]!))
          .toList(growable: false),
    );
    if (!draft.isValid()) {
      AppToast.show(
        context,
        l10n.termsValidationError,
        tone: AppToastTone.danger,
      );
      return;
    }
    Navigator.of(context).pop(draft);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = BeautyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;

    return SafeArea(
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.9,
        maxChildSize: 0.95,
        builder: (context, scrollController) => ListView(
          controller: scrollController,
          padding: EdgeInsets.fromLTRB(
            BeautySpacing.gutter,
            BeautySpacing.space16,
            BeautySpacing.gutter,
            MediaQuery.of(context).viewInsets.bottom + BeautySpacing.space24,
          ),
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    l10n.termsEditorTitle,
                    style: textTheme.titleLarge,
                  ),
                ),
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.surfaceMuted,
                    borderRadius: BeautyRadii.pill,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: BeautySpacing.space8,
                      vertical: BeautySpacing.space4,
                    ),
                    child: Text(
                      l10n.termsVersionBadge(widget.versionNo),
                      style: textTheme.labelSmall,
                    ),
                  ),
                ),
              ],
            ),
            if (widget.counterpartySigned) ...[
              const SizedBox(height: BeautySpacing.space12),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: colors.warningContainer,
                  borderRadius: BeautyRadii.sm,
                ),
                child: Padding(
                  padding: const EdgeInsets.all(BeautySpacing.space12),
                  child: Text(
                    l10n.termsNewVersionWarning,
                    style: textTheme.bodySmall?.copyWith(color: colors.warning),
                  ),
                ),
              ),
            ],
            const SizedBox(height: BeautySpacing.space16),
            Wrap(
              spacing: BeautySpacing.space8,
              children: [
                for (final c in const ['PAID', 'TFP', 'NEGOTIABLE'])
                  ChoiceChip(
                    label: Text(
                      c == 'PAID'
                          ? l10n.directoryCompPaid
                          : c == 'TFP'
                          ? l10n.directoryCompTfp
                          : l10n.directoryCompNegotiable,
                    ),
                    selected: _compType == c,
                    onSelected: (_) => setState(() => _compType = c),
                  ),
              ],
            ),
            if (_compType != 'TFP') ...[
              const SizedBox(height: BeautySpacing.space12),
              TextField(
                controller: _amountCtrl,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: l10n.termsCompAmountLabel,
                ),
              ),
            ],
            const SizedBox(height: BeautySpacing.space16),
            Text(l10n.termsDeliverablesTitle, style: textTheme.titleSmall),
            for (var i = 0; i < _deliverables.length; i++)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(_deliverables[i].type),
                subtitle: Text(
                  '${_deliverables[i].quantity} · ${_deliverables[i].owedBy == 'BRAND' ? l10n.termsDeliverableOwedByBrand : l10n.termsDeliverableOwedByModel}',
                ),
                trailing: IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => setState(() => _deliverables.removeAt(i)),
                ),
              ),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _newDelivCtrl,
                    decoration: InputDecoration(
                      labelText: l10n.termsDeliverableTypeLabel,
                    ),
                  ),
                ),
                const SizedBox(width: BeautySpacing.space8),
                AppButton(
                  label: l10n.termsAddDeliverableCta,
                  size: AppButtonSize.sm,
                  variant: AppButtonVariant.outline,
                  onPressed: _addDeliverable,
                ),
              ],
            ),
            const SizedBox(height: BeautySpacing.space16),
            TextField(
              controller: _brandRespCtrl,
              maxLines: 2,
              decoration: InputDecoration(labelText: l10n.termsBrandRespLabel),
            ),
            const SizedBox(height: BeautySpacing.space12),
            TextField(
              controller: _modelRespCtrl,
              maxLines: 2,
              decoration: InputDecoration(labelText: l10n.termsModelRespLabel),
            ),
            const SizedBox(height: BeautySpacing.space16),
            Text(l10n.termsRightsTitle, style: textTheme.titleSmall),
            for (final scope in canonicalRightsScopes)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(_scopeLabel(l10n, scope)),
                subtitle: _scopeHint(l10n, scope) == null
                    ? null
                    : Text(
                        _scopeHint(l10n, scope)!,
                        style: textTheme.bodySmall,
                      ),
                value: _rightsAllowed[scope] ?? false,
                onChanged: (value) =>
                    setState(() => _rightsAllowed[scope] = value),
              ),
            const SizedBox(height: BeautySpacing.space16),
            AppButton(label: l10n.termsSendOfferCta, onPressed: _submit),
          ],
        ),
      ),
    );
  }
}
