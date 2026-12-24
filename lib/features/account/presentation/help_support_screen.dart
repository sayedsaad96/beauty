import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/app_toast.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

typedef ExternalUrlLauncher = Future<bool> Function(Uri uri);

class HelpSupportScreen extends StatelessWidget {
  const HelpSupportScreen({
    this.onBack,
    this.onOpenRecovery,
    this.urlLauncher,
    this.supportWhatsAppUri,
    this.supportEmailUri,
    super.key,
  });

  final VoidCallback? onBack;
  final VoidCallback? onOpenRecovery;
  final ExternalUrlLauncher? urlLauncher;
  final Uri? supportWhatsAppUri;
  final Uri? supportEmailUri;

  static final Uri _defaultWhatsApp = Uri.parse('https://wa.me/201000000000');
  static final Uri _defaultEmail = Uri.parse('mailto:support@beauty.invalid');

  Future<void> _open(BuildContext context, Uri uri) async {
    final l10n = AppLocalizations.of(context)!;
    final launch =
        urlLauncher ??
        ((target) => launchUrl(target, mode: LaunchMode.externalApplication));
    final ok = await launch(uri);
    if (!ok && context.mounted) {
      AppToast.show(
        context,
        l10n.accountHelpLaunchFailed,
        tone: AppToastTone.danger,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = BeautyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;

    final faqs = [
      (l10n.accountHelpFaqBookingQ, l10n.accountHelpFaqBookingA),
      (l10n.accountHelpFaqPhoneQ, l10n.accountHelpFaqPhoneA),
      (l10n.accountHelpFaqPrivacyQ, l10n.accountHelpFaqPrivacyA),
    ];

    return Scaffold(
      appBar: AppTopBar(
        title: l10n.accountHelpTitle,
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
              Semantics(
                header: true,
                child: Text(
                  l10n.accountHelpFaqHeading,
                  style: textTheme.titleLarge,
                ),
              ),
              const SizedBox(height: BeautySpacing.space12),
              for (final (question, answer) in faqs) ...[
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(question, style: textTheme.titleSmall),
                      const SizedBox(height: BeautySpacing.space6),
                      Text(
                        answer,
                        style: textTheme.bodyMedium?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: BeautySpacing.space10),
              ],
              const SizedBox(height: BeautySpacing.space12),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(
                        l10n.accountHelpContactHeading,
                        style: textTheme.titleMedium,
                      ),
                    ),
                    const SizedBox(height: BeautySpacing.space6),
                    Text(
                      l10n.accountHelpContactNote,
                      style: textTheme.bodyMedium?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: BeautySpacing.space16),
                    AppButton(
                      label: l10n.accountHelpContactWhatsApp,
                      icon: const Icon(LucideIcons.messageCircle),
                      onPressed: () => _open(
                        context,
                        supportWhatsAppUri ?? _defaultWhatsApp,
                      ),
                    ),
                    const SizedBox(height: BeautySpacing.space10),
                    AppButton(
                      label: l10n.accountHelpContactEmail,
                      variant: AppButtonVariant.outline,
                      icon: const Icon(LucideIcons.mail),
                      onPressed: () =>
                          _open(context, supportEmailUri ?? _defaultEmail),
                    ),
                    if (onOpenRecovery != null) ...[
                      const SizedBox(height: BeautySpacing.space10),
                      AppButton(
                        label: l10n.recoveryTitle,
                        variant: AppButtonVariant.ghost,
                        icon: const Icon(LucideIcons.keyRound),
                        onPressed: onOpenRecovery,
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
