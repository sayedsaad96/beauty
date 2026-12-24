import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

class SafetyCenterScreen extends StatelessWidget {
  const SafetyCenterScreen({
    this.onOpenBlocks,
    this.onOpenReports,
    this.onOpenAppeals,
    this.onBack,
    super.key,
  });

  final VoidCallback? onOpenBlocks;
  final VoidCallback? onOpenReports;
  final VoidCallback? onOpenAppeals;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppTopBar(title: l10n.safetyCenterTitle, onBack: onBack),
      body: SafeArea(
        top: false,
        child: ListView(
          padding: const EdgeInsets.all(BeautySpacing.gutter),
          children: [
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(l10n.safetyRulesTitle, style: textTheme.titleMedium),
                  const SizedBox(height: BeautySpacing.space8),
                  Text(l10n.safetyRulesBody, style: textTheme.bodyMedium),
                ],
              ),
            ),
            const SizedBox(height: BeautySpacing.space12),
            AppCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l10n.safetyBadgeLegendTitle,
                    style: textTheme.titleMedium,
                  ),
                  const SizedBox(height: BeautySpacing.space8),
                  Text(
                    '• ${l10n.modelOnboardingPhoneBadge}',
                    style: textTheme.bodySmall,
                  ),
                  Text(
                    '• ${l10n.verificationSuccessCaveat}',
                    style: textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            const SizedBox(height: BeautySpacing.space16),
            _NavTile(
              icon: LucideIcons.ban,
              label: l10n.safetyBlocksLink,
              onTap: onOpenBlocks,
            ),
            _NavTile(
              icon: LucideIcons.flag,
              label: l10n.safetyReportsLink,
              onTap: onOpenReports,
            ),
            _NavTile(
              icon: LucideIcons.scale,
              label: l10n.safetyAppealsLink,
              onTap: onOpenAppeals,
            ),
          ],
        ),
      ),
    );
  }
}

class _NavTile extends StatelessWidget {
  const _NavTile({required this.icon, required this.label, this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: ExcludeSemantics(child: Icon(icon)),
    title: Text(label),
    trailing: const ExcludeSemantics(child: Icon(LucideIcons.chevronLeft)),
    onTap: onTap,
  );
}
