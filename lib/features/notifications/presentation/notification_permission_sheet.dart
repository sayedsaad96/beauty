import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class NotificationPermissionSheet extends StatelessWidget {
  const NotificationPermissionSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final textTheme = Theme.of(context).textTheme;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(BeautySpacing.gutter),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              l10n.notificationsPermissionTitle,
              style: textTheme.titleLarge,
            ),
            const SizedBox(height: BeautySpacing.space8),
            Text(l10n.notificationsPermissionBody, style: textTheme.bodyMedium),
            const SizedBox(height: BeautySpacing.space16),
            AppButton(
              label: l10n.notificationsPermissionAllow,
              onPressed: () => Navigator.of(context).pop(true),
            ),
            const SizedBox(height: BeautySpacing.space8),
            AppButton(
              label: l10n.notificationsPermissionLater,
              variant: AppButtonVariant.ghost,
              onPressed: () => Navigator.of(context).pop(false),
            ),
          ],
        ),
      ),
    );
  }
}
