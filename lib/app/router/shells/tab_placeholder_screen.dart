import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/decorations.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class TabPlaceholderScreen extends StatelessWidget {
  const TabPlaceholderScreen({
    required this.title,
    this.subtitle,
    this.backLabel,
    this.onBack,
    this.primaryActionLabel,
    this.onPrimaryAction,
    this.secondaryActionLabel,
    this.onSecondaryAction,
    super.key,
  });

  final String title;
  final String? subtitle;
  final String? backLabel;
  final VoidCallback? onBack;
  final String? primaryActionLabel;
  final VoidCallback? onPrimaryAction;
  final String? secondaryActionLabel;
  final VoidCallback? onSecondaryAction;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = BeautyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      appBar: AppTopBar(title: title, backLabel: backLabel, onBack: onBack),
      body: SafeArea(
        top: false,
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(BeautySpacing.gutter),
            child: AppCard(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Center(child: Wordmark(size: WordmarkSize.sm)),
                  const SizedBox(height: BeautySpacing.space12),
                  const Ornament(),
                  const SizedBox(height: BeautySpacing.space12),
                  Text(
                    subtitle ?? l10n.placeholderFeatureSubtitle,
                    textAlign: TextAlign.center,
                    style: textTheme.bodyMedium?.copyWith(
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                  if (primaryActionLabel != null &&
                      onPrimaryAction != null) ...[
                    const SizedBox(height: BeautySpacing.space16),
                    AppButton(
                      label: primaryActionLabel!,
                      onPressed: onPrimaryAction,
                    ),
                  ],
                  if (secondaryActionLabel != null &&
                      onSecondaryAction != null) ...[
                    const SizedBox(height: BeautySpacing.space8),
                    AppButton(
                      label: secondaryActionLabel!,
                      variant: AppButtonVariant.outline,
                      onPressed: onSecondaryAction,
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
