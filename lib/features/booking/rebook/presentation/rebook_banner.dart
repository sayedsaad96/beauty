import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

/// Displays current-catalog disclaimer during rebook mode.
/// Never displays "0% commission" or copies prior deposit status.
class RebookBanner extends StatelessWidget {
  const RebookBanner({this.removedServices = const [], super.key});

  final List<String> removedServices;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = BeautyTokens.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: BeautySpacing.space12),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surfaceAccent,
          borderRadius: BeautyRadii.md,
        ),
        child: Padding(
          padding: const EdgeInsets.all(BeautySpacing.space12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l10n.rebookCurrentPricesBanner,
                style: Theme.of(context).textTheme.bodyMedium,
              ),
              if (removedServices.isNotEmpty) ...[
                const SizedBox(height: BeautySpacing.space4),
                Text(
                  l10n.rebookRemovedServicesWarning(removedServices.join('، ')),
                  style: Theme.of(context).textTheme.bodySmall
                      ?.copyWith(color: colors.warning),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
