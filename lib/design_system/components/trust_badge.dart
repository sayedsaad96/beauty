import 'package:beauty/design_system/components/overlays.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

enum TrustBadgeVariant {
  phoneVerified,
  photoVerified,
  photoPending,
  professionalAccess,
}

class TrustBadge extends StatelessWidget {
  const TrustBadge({required this.variant, super.key});
  final TrustBadgeVariant variant;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = BeautyTokens.of(context);
    final (label, explanation, icon) = switch (variant) {
      TrustBadgeVariant.phoneVerified => (
        l10n.designTrustPhone,
        l10n.designTrustPhoneBody,
        LucideIcons.circleCheck,
      ),
      TrustBadgeVariant.photoVerified => (
        l10n.designTrustPhoto,
        l10n.designTrustPhotoBody,
        LucideIcons.shieldCheck,
      ),
      TrustBadgeVariant.photoPending => (
        l10n.designTrustPending,
        l10n.designTrustPendingBody,
        LucideIcons.clock,
      ),
      TrustBadgeVariant.professionalAccess => (
        l10n.designTrustProfessional,
        l10n.designTrustProfessionalBody,
        LucideIcons.sparkles,
      ),
    };
    final pending = variant == TrustBadgeVariant.photoPending;
    final foreground = pending ? colors.warning : colors.success;
    void explain() {
      AppBottomSheet.show<void>(
        context,
        title: label,
        child: Text(explanation),
      );
    }

    return Semantics(
      button: true,
      label: label,
      onTap: explain,
      child: ExcludeSemantics(
        child: Material(
          color: pending ? colors.warningContainer : colors.successContainer,
          borderRadius: BeautyRadii.pill,
          child: InkWell(
            onTap: explain,
            borderRadius: BeautyRadii.pill,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: BeautySpacing.minTouchTarget,
                minWidth: BeautySpacing.minTouchTarget,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: BeautySpacing.space12,
                  vertical: BeautySpacing.space8,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 18, color: foreground),
                    const SizedBox(width: BeautySpacing.space6),
                    Flexible(
                      child: Text(
                        label,
                        style: Theme.of(context).textTheme.labelMedium
                            ?.copyWith(color: foreground),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
