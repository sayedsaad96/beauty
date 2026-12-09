import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/decorations.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/motion.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({required this.onContinue, super.key});

  final VoidCallback onContinue;

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  AnimationController? _entrance;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final motion = BeautyMotion.of(context);
    if (_entrance == null) {
      _entrance = AnimationController(
        vsync: this,
        duration: motion.enter,
        value: motion.reducedMotion ? 1.0 : 0.0,
      );
      if (!motion.reducedMotion) {
        _entrance!.forward();
      }
    } else if (motion.reducedMotion && _entrance!.value < 1.0) {
      _entrance!.value = 1.0;
    }
  }

  @override
  void dispose() {
    _entrance?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = BeautyTokens.of(context);
    final textTheme = Theme.of(context).textTheme;
    final motion = BeautyMotion.of(context);
    final animation = _entrance!;

    return Scaffold(
      backgroundColor: colors.plumDeep,
      body: Stack(
        children: [
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(gradient: colors.bloomChampagne),
            ),
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(gradient: colors.bloomRose),
            ),
          ),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                padding: const EdgeInsets.all(BeautySpacing.space24),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight:
                        (constraints.maxHeight - BeautySpacing.space24 * 2)
                            .clamp(0.0, double.infinity),
                  ),
                  child: FadeTransition(
                    opacity: motion.reducedMotion
                        ? const AlwaysStoppedAnimation(1.0)
                        : CurvedAnimation(
                            parent: animation,
                            curve: BeautyMotion.easeEmphasized,
                          ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          l10n.splashRegionTag,
                          textAlign: TextAlign.center,
                          style: textTheme.labelMedium?.copyWith(
                            color: colors.champagne,
                          ),
                        ),
                        const SizedBox(height: BeautySpacing.space24),
                        const Center(child: _VanityMirrorArch()),
                        const SizedBox(height: BeautySpacing.space24),
                        Column(
                          children: [
                            const Wordmark(size: WordmarkSize.lg, foil: true),
                            const SizedBox(height: BeautySpacing.space16),
                            Semantics(
                              header: true,
                              child: Text(
                                l10n.splashHeadline,
                                textAlign: TextAlign.center,
                                style: textTheme.headlineMedium?.copyWith(
                                  color: colors.onPrimary,
                                ),
                              ),
                            ),
                            const SizedBox(height: BeautySpacing.space12),
                            const Padding(
                              padding: EdgeInsets.symmetric(
                                horizontal: BeautySpacing.space32,
                              ),
                              child: Ornament(),
                            ),
                            const SizedBox(height: BeautySpacing.space12),
                            Text(
                              l10n.splashSubtitle,
                              textAlign: TextAlign.center,
                              style: textTheme.bodyMedium?.copyWith(
                                color: colors.champagne,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: BeautySpacing.space24),
                        AppButton(
                          label: l10n.splashStartCta,
                          variant: AppButtonVariant.secondary,
                          onPressed: widget.onContinue,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _VanityMirrorArch extends StatelessWidget {
  const _VanityMirrorArch();

  static const double _width = 180;
  static const double _height = 232;

  @override
  Widget build(BuildContext context) {
    final colors = BeautyTokens.of(context);
    return ExcludeSemantics(
      child: Stack(
        alignment: Alignment.center,
        clipBehavior: Clip.none,
        children: [
          Container(
            width: _width + BeautySpacing.space24,
            height: _height + BeautySpacing.space24,
            decoration: BoxDecoration(
              borderRadius: BeautyRadii.arch(_width + BeautySpacing.space24),
              border: Border.all(color: colors.bronze.withValues(alpha: 0.2)),
            ),
          ),
          Container(
            width: _width + BeautySpacing.space12,
            height: _height + BeautySpacing.space12,
            decoration: BoxDecoration(
              borderRadius: BeautyRadii.arch(_width + BeautySpacing.space12),
              border: Border.all(color: colors.bronze.withValues(alpha: 0.45)),
            ),
          ),
          ClipRRect(
            borderRadius: BeautyRadii.arch(_width),
            child: SizedBox(
              width: _width,
              height: _height,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: colors.primaryButtonGradient,
                ),
                child: const Center(
                  child: Sparkle(size: BeautySpacing.space32),
                ),
              ),
            ),
          ),
          const PositionedDirectional(
            top: -BeautySpacing.space6,
            end: BeautySpacing.space16,
            child: Sparkle(size: 16),
          ),
          const PositionedDirectional(
            bottom: BeautySpacing.space24,
            start: -BeautySpacing.space6,
            child: Sparkle(size: 12),
          ),
        ],
      ),
    );
  }
}
