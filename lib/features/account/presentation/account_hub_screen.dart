import 'package:beauty/core/links/attribution_token_store.dart';
import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/app_toast.dart';
import 'package:beauty/design_system/components/cards.dart';
import 'package:beauty/design_system/components/decorations.dart';
import 'package:beauty/design_system/components/formatted_text.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/design_system/components/overlays.dart';
import 'package:beauty/design_system/components/trust_badge.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/auth/data/auth_repository.dart';
import 'package:beauty/features/booking/data/booking_draft_store.dart';
import 'package:beauty/features/legal/domain/legal_document.dart';
import 'package:beauty/features/legal/presentation/legal_document_sheet.dart';
import 'package:beauty/features/notifications/data/push_token_manager.dart';
import 'package:beauty/features/role_switch/domain/capabilities.dart';
import 'package:beauty/features/role_switch/presentation/capabilities_provider.dart';
import 'package:beauty/features/role_switch/presentation/role_switcher_sheet.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

class AccountHubScreen extends ConsumerWidget {
  const AccountHubScreen({
    required this.onSignIn,
    required this.onExperienceSelected,
    required this.onAddBrand,
    required this.onAddModel,
    this.onSignedOut,
    this.onOpenSection,
    this.onOpenDevCatalog,
    super.key,
  });

  final VoidCallback onSignIn;
  final ValueChanged<ActiveExperienceSelection> onExperienceSelected;
  final VoidCallback onAddBrand;
  final VoidCallback onAddModel;
  final VoidCallback? onSignedOut;
  final ValueChanged<String>? onOpenSection;
  final VoidCallback? onOpenDevCatalog;

  Future<void> _confirmSignOut(BuildContext context, WidgetRef ref) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await ConfirmDialog.show(
      context,
      title: l10n.authSignOutConfirmTitle,
      message: l10n.authSignOutConfirmMessage,
      confirmLabel: l10n.authSignOut,
      cancelLabel: l10n.designCancel,
      destructive: true,
    );
    if (confirmed == null || !context.mounted) return;
    try {
      await ref.read(pushTokenManagerProvider).unregisterCurrentDevice();
    } catch (_) {
      // Sign-out always proceeds even if device unregister fails offline.
    }
    try {
      await ref.read(bookingDraftStoreProvider).clear();
    } catch (_) {
      // Sign-out always proceeds even if draft clearing fails.
    }
    try {
      await ref.read(attributionTokenStoreProvider).clearAll();
    } catch (_) {
      // Sign-out always proceeds even if attribution clearing fails.
    }
    await ref.read(authRepositoryProvider).signOut();
    await ref.read(activeExperienceProvider.notifier).clearLocal();
    if (!context.mounted) return;
    AppToast.show(
      context,
      l10n.accountHubSignedOut,
      tone: AppToastTone.neutral,
    );
    onSignedOut?.call();
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context)!;
    final colors = BeautyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;
    final capabilities =
        ref.watch(userCapabilitiesProvider).asData?.value ??
        UserCapabilities.guest;
    final active = ref.watch(activeExperienceProvider);
    final isSignedIn = capabilities.isAuthenticated;

    String? phone;
    if (isSignedIn) {
      try {
        phone = ref.watch(currentAuthSessionProvider)?.phoneE164;
      } catch (_) {
        phone = null;
      }
    }

    return Scaffold(
      appBar: AppTopBar(title: l10n.accountHubTitle),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(BeautySpacing.gutter),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isSignedIn
                                    ? experienceLabel(l10n, active.experience)
                                    : l10n.accountHubGuestTitle,
                                style: textTheme.titleLarge,
                              ),
                              const SizedBox(height: BeautySpacing.space4),
                              if (isSignedIn && phone != null)
                                PhoneText(phone, masked: true)
                              else if (!isSignedIn)
                                Text(
                                  l10n.accountHubGuestSubtitle,
                                  style: textTheme.bodyMedium?.copyWith(
                                    color: colors.onSurfaceVariant,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: BeautySpacing.space8),
                        DecoratedBox(
                          decoration: BoxDecoration(
                            color: colors.surfaceAccent,
                            borderRadius: BeautyRadii.pill,
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: BeautySpacing.space12,
                              vertical: BeautySpacing.space6,
                            ),
                            child: Text(
                              experienceLabel(l10n, active.experience),
                              style: textTheme.labelMedium?.copyWith(
                                color: colors.bronzeText,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (isSignedIn) ...[
                      const SizedBox(height: BeautySpacing.space12),
                      Wrap(
                        spacing: BeautySpacing.space8,
                        runSpacing: BeautySpacing.space8,
                        children: [
                          const TrustBadge(
                            variant: TrustBadgeVariant.phoneVerified,
                          ),
                          if (capabilities.hasTrustedBrand &&
                              (active.experience ==
                                      AppExperience.makeupArtist ||
                                  active.experience ==
                                      AppExperience.beautyCenter))
                            const TrustBadge(
                              variant: TrustBadgeVariant.professionalAccess,
                            ),
                        ],
                      ),
                    ],
                    const SizedBox(height: BeautySpacing.space16),
                    if (!isSignedIn)
                      AppButton(
                        label: l10n.accountHubSignInCta,
                        onPressed: onSignIn,
                      )
                    else
                      AppButton(
                        label: l10n.accountHubSwitchRoleCta,
                        variant: AppButtonVariant.outline,
                        icon: const Icon(LucideIcons.arrowLeftRight),
                        onPressed: () => RoleSwitcherSheet.show(
                          context,
                          onSelected: onExperienceSelected,
                          onAddBrand: onAddBrand,
                          onAddModel: onAddModel,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: BeautySpacing.space16),
              AppCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (isSignedIn) ...[
                      _AccountRow(
                        label: l10n.accountEditProfileTitle,
                        icon: LucideIcons.pencil,
                        onPressed: () => onOpenSection?.call('profile'),
                      ),
                      const HairlineGold(),
                      _AccountRow(
                        label: l10n.accountPhoneChangeTitle,
                        icon: LucideIcons.smartphone,
                        onPressed: () => onOpenSection?.call('phone'),
                      ),
                      const HairlineGold(),
                      _AccountRow(
                        label: l10n.accountHubNotifications,
                        icon: LucideIcons.bell,
                        onPressed: () => onOpenSection?.call('notifications'),
                      ),
                      const HairlineGold(),
                      _AccountRow(
                        label: l10n.accountHubSafety,
                        icon: LucideIcons.shieldCheck,
                        onPressed: () => onOpenSection?.call('safety'),
                      ),
                      const HairlineGold(),
                      _AccountRow(
                        label: l10n.accountHubPrivacy,
                        icon: LucideIcons.lock,
                        onPressed: () => onOpenSection?.call('privacy'),
                      ),
                      const HairlineGold(),
                      _AccountRow(
                        label: l10n.accountExportTitle,
                        icon: LucideIcons.download,
                        onPressed: () => onOpenSection?.call('export'),
                      ),
                      const HairlineGold(),
                      _AccountRow(
                        label: l10n.accountDeletionTitle,
                        icon: LucideIcons.trash2,
                        onPressed: () => onOpenSection?.call('deletion'),
                      ),
                      const HairlineGold(),
                    ],
                    _AccountRow(
                      label: l10n.accountLegalHubTitle,
                      icon: LucideIcons.scale,
                      onPressed: () => onOpenSection?.call('legal'),
                    ),
                    const HairlineGold(),
                    _AccountRow(
                      label: l10n.accountHubLegalTerms,
                      icon: LucideIcons.fileText,
                      onPressed: () => LegalDocumentSheet.show(
                        context,
                        docType: LegalDocType.terms,
                      ),
                    ),
                    const HairlineGold(),
                    _AccountRow(
                      label: l10n.accountHubLegalPrivacy,
                      icon: LucideIcons.fileText,
                      onPressed: () => LegalDocumentSheet.show(
                        context,
                        docType: LegalDocType.privacy,
                      ),
                    ),
                    const HairlineGold(),
                    _AccountRow(
                      label: l10n.accountHubHelp,
                      icon: LucideIcons.circleHelp,
                      onPressed: () => onOpenSection?.call('help'),
                    ),
                  ],
                ),
              ),
              if (onOpenDevCatalog != null) ...[
                const SizedBox(height: BeautySpacing.space16),
                AppButton(
                  label: l10n.designCatalog,
                  variant: AppButtonVariant.nude,
                  onPressed: onOpenDevCatalog,
                ),
              ],
              if (isSignedIn) ...[
                const SizedBox(height: BeautySpacing.space16),
                AppButton(
                  label: l10n.authSignOut,
                  variant: AppButtonVariant.ghost,
                  icon: const Icon(LucideIcons.logOut),
                  onPressed: () => _confirmSignOut(context, ref),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _AccountRow extends StatelessWidget {
  const _AccountRow({
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = BeautyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      label: label,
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
                ExcludeSemantics(child: Icon(icon, color: colors.bronzeText)),
                const SizedBox(width: BeautySpacing.space12),
                Expanded(child: Text(label, style: textTheme.bodyLarge)),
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
