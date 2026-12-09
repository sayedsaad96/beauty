import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/decorations.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({
    required this.onBrowseAsGuest,
    required this.onSignIn,
    super.key,
  });

  final VoidCallback onBrowseAsGuest;
  final VoidCallback onSignIn;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = BeautyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.all(BeautySpacing.gutter),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: (constraints.maxHeight - BeautySpacing.gutter * 2)
                    .clamp(0.0, double.infinity),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ClipRRect(
                    borderRadius: BeautyRadii.xl,
                    child: Stack(
                      children: [
                        Positioned.fill(
                          child: ColoredBox(color: colors.plumDeep),
                        ),
                        Positioned.fill(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: colors.bloomChampagne,
                            ),
                          ),
                        ),
                        Positioned.fill(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: colors.bloomRose,
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.all(BeautySpacing.space24),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Wordmark(size: WordmarkSize.sm, foil: true),
                              const SizedBox(height: BeautySpacing.space20),
                              const Align(
                                alignment: AlignmentDirectional.centerEnd,
                                child: ArchImage(
                                  width: 112,
                                  height: 132,
                                  small: true,
                                ),
                              ),
                              const SizedBox(height: BeautySpacing.space16),
                              DecoratedBox(
                                decoration: BoxDecoration(
                                  color: colors.onPrimary.withValues(
                                    alpha: 0.14,
                                  ),
                                  borderRadius: BeautyRadii.pill,
                                  border: Border.all(
                                    color: colors.champagne.withValues(
                                      alpha: 0.35,
                                    ),
                                  ),
                                ),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: BeautySpacing.space12,
                                    vertical: BeautySpacing.space6,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Sparkle(size: 12),
                                      const SizedBox(
                                        width: BeautySpacing.space6,
                                      ),
                                      Flexible(
                                        child: Text(
                                          l10n.welcomeBadge,
                                          style: textTheme.labelMedium
                                              ?.copyWith(
                                                color: colors.onPrimary,
                                              ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(height: BeautySpacing.space12),
                              Semantics(
                                header: true,
                                child: Text(
                                  l10n.welcomeHeadline,
                                  style: textTheme.headlineMedium?.copyWith(
                                    color: colors.onPrimary,
                                  ),
                                ),
                              ),
                              const SizedBox(height: BeautySpacing.space8),
                              Text(
                                l10n.welcomeSubtitle,
                                style: textTheme.bodyMedium?.copyWith(
                                  color: colors.champagne,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: BeautySpacing.space24),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      AppButton(
                        label: l10n.welcomeBrowseGuest,
                        onPressed: onBrowseAsGuest,
                      ),
                      const SizedBox(height: BeautySpacing.space12),
                      AppButton(
                        label: l10n.welcomeSignInOrCreate,
                        variant: AppButtonVariant.outline,
                        onPressed: onSignIn,
                      ),
                      const SizedBox(height: BeautySpacing.space16),
                      const Padding(
                        padding: EdgeInsets.symmetric(
                          horizontal: BeautySpacing.space24,
                        ),
                        child: Ornament(),
                      ),
                      const SizedBox(height: BeautySpacing.space12),
                      Text(
                        l10n.welcomeSingleAccountNote,
                        textAlign: TextAlign.center,
                        style: textTheme.bodySmall?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
