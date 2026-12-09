import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/decorations.dart';
import 'package:beauty/design_system/components/overlays.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/features/role_switch/domain/capabilities.dart';
import 'package:beauty/features/role_switch/presentation/capabilities_provider.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

String experienceLabel(AppLocalizations l10n, AppExperience experience) =>
    switch (experience) {
      AppExperience.guest => l10n.roleExperienceGuest,
      AppExperience.client => l10n.roleExperienceClient,
      AppExperience.makeupArtist => l10n.roleExperienceMakeupArtist,
      AppExperience.beautyCenter => l10n.roleExperienceBeautyCenter,
      AppExperience.model => l10n.roleExperienceModel,
    };

class RoleSwitcherSheet extends ConsumerWidget {
  const RoleSwitcherSheet({
    required this.onSelected,
    required this.onAddBrand,
    required this.onAddModel,
    super.key,
  });

  final ValueChanged<ActiveExperienceSelection> onSelected;
  final VoidCallback onAddBrand;
  final VoidCallback onAddModel;

  static Future<void> show(
    BuildContext context, {
    required ValueChanged<ActiveExperienceSelection> onSelected,
    required VoidCallback onAddBrand,
    required VoidCallback onAddModel,
  }) {
    final l10n = AppLocalizations.of(context)!;
    return AppBottomSheet.show<void>(
      context,
      title: l10n.roleSwitcherTitle,
      subtitle: l10n.roleSwitcherSubtitle,
      child: RoleSwitcherSheet(
        onSelected: onSelected,
        onAddBrand: onAddBrand,
        onAddModel: onAddModel,
      ),
    );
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

    final entries = <_RoleEntry>[];
    if (capabilities.isClient) {
      entries.add(
        _RoleEntry(
          selection: const ActiveExperienceSelection(AppExperience.client),
          title: l10n.roleExperienceClient,
          subtitle: l10n.roleSwitcherClientDesc,
        ),
      );
    }
    for (final membership in capabilities.brandMemberships) {
      entries.add(
        _RoleEntry(
          selection: ActiveExperienceSelection(
            membership.experience,
            brandId: membership.brandId,
          ),
          title: membership.brandName.isNotEmpty
              ? '${experienceLabel(l10n, membership.experience)} — ${membership.brandName}'
              : experienceLabel(l10n, membership.experience),
          subtitle: l10n.roleSwitcherBusinessDesc,
        ),
      );
    }
    if (capabilities.isModel) {
      entries.add(
        _RoleEntry(
          selection: const ActiveExperienceSelection(AppExperience.model),
          title: l10n.roleExperienceModel,
          subtitle: l10n.roleSwitcherModelDesc,
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final entry in entries) ...[
          _RoleTile(
            title: entry.title,
            subtitle: entry.subtitle,
            selected: active == entry.selection,
            onPressed: () async {
              final changed = await ref
                  .read(activeExperienceProvider.notifier)
                  .select(entry.selection);
              if (!context.mounted || !changed) return;
              Navigator.of(context).pop();
              onSelected(entry.selection);
            },
          ),
          const SizedBox(height: BeautySpacing.space10),
        ],
        if (!capabilities.hasAnyBrand || !capabilities.isModel) ...[
          const SizedBox(height: BeautySpacing.space6),
          const HairlineGold(),
          const SizedBox(height: BeautySpacing.space16),
          Semantics(
            header: true,
            child: Text(
              l10n.roleSwitcherAddSectionTitle,
              style: textTheme.titleSmall?.copyWith(
                color: colors.onSurfaceVariant,
              ),
            ),
          ),
          const SizedBox(height: BeautySpacing.space10),
          if (!capabilities.hasAnyBrand) ...[
            AppButton(
              label: l10n.roleSwitcherAddBrand,
              variant: AppButtonVariant.outline,
              icon: const Icon(LucideIcons.plus),
              onPressed: () {
                Navigator.of(context).pop();
                onAddBrand();
              },
            ),
            const SizedBox(height: BeautySpacing.space10),
          ],
          if (!capabilities.isModel)
            AppButton(
              label: l10n.roleSwitcherAddModel,
              variant: AppButtonVariant.nude,
              icon: const Icon(LucideIcons.plus),
              onPressed: () {
                Navigator.of(context).pop();
                onAddModel();
              },
            ),
        ],
      ],
    );
  }
}

class _RoleEntry {
  const _RoleEntry({
    required this.selection,
    required this.title,
    required this.subtitle,
  });

  final ActiveExperienceSelection selection;
  final String title;
  final String subtitle;
}

class _RoleTile extends StatelessWidget {
  const _RoleTile({
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onPressed,
  });

  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = BeautyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      selected: selected,
      label: title,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: selected ? colors.primary : colors.surfaceCard,
          borderRadius: BeautyRadii.lg,
          border: Border.all(color: selected ? colors.primary : colors.outline),
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onPressed,
            borderRadius: BeautyRadii.lg,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: BeautySpacing.minTouchTarget,
              ),
              child: Padding(
                padding: const EdgeInsets.all(BeautySpacing.cardPadding),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: textTheme.titleMedium?.copyWith(
                              color: selected
                                  ? colors.onPrimary
                                  : colors.onSurface,
                            ),
                          ),
                          const SizedBox(height: BeautySpacing.space4),
                          Text(
                            subtitle,
                            style: textTheme.bodySmall?.copyWith(
                              color: selected
                                  ? colors.champagne
                                  : colors.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (selected) ...[
                      const SizedBox(width: BeautySpacing.space12),
                      ExcludeSemantics(
                        child: Icon(LucideIcons.check, color: colors.champagne),
                      ),
                    ],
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
