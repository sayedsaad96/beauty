import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/decorations.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/legal/domain/legal_document.dart';
import 'package:beauty/features/legal/presentation/legal_document_sheet.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

class LegalDocumentsHubScreen extends StatelessWidget {
  const LegalDocumentsHubScreen({this.onBack, super.key});

  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = BeautyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppTopBar(
        title: l10n.accountLegalHubTitle,
        backLabel: l10n.designBack,
        onBack: onBack,
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(BeautySpacing.gutter),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.accountLegalHubSubtitle,
                style: textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: BeautySpacing.space16),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (var i = 0; i < LegalDocType.values.length; i++) ...[
                      if (i > 0) const HairlineGold(),
                      _LegalDocRow(
                        title: legalDocTitle(l10n, LegalDocType.values[i]),
                        onPressed: () => LegalDocumentSheet.show(
                          context,
                          docType: LegalDocType.values[i],
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LegalDocRow extends StatelessWidget {
  const _LegalDocRow({required this.title, required this.onPressed});

  final String title;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = BeautyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      label: title,
      child: InkWell(
        onTap: onPressed,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: BeautySpacing.minTouchTarget,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              vertical: BeautySpacing.space12,
            ),
            child: Row(
              children: [
                ExcludeSemantics(
                  child: Icon(LucideIcons.fileText, color: colors.bronzeText),
                ),
                const SizedBox(width: BeautySpacing.space12),
                Expanded(child: Text(title, style: textTheme.bodyLarge)),
                ExcludeSemantics(
                  child: Icon(
                    LucideIcons.chevronRightDir,
                    color: colors.onSurfaceVariant,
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
