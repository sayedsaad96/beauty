import 'package:beauty/design_system/components/decorations.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/elevation.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

class AppCard extends StatelessWidget {
  const AppCard({required this.child, this.onPressed, super.key});
  final Widget child;
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) {
    final colors = BeautyTokens.of(context);
    final content = Padding(
      padding: const EdgeInsets.all(BeautySpacing.cardPadding),
      child: child,
    );
    return DecoratedBox(
      decoration: const BoxDecoration(
        borderRadius: BeautyRadii.lg,
        boxShadow: BeautyElevation.e1,
      ),
      child: Material(
        color: colors.surfaceCard,
        borderRadius: BeautyRadii.lg,
        child: onPressed == null
            ? content
            : InkWell(
                onTap: onPressed,
                borderRadius: BeautyRadii.lg,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minWidth: BeautySpacing.minTouchTarget,
                    minHeight: BeautySpacing.minTouchTarget,
                  ),
                  child: content,
                ),
              ),
      ),
    );
  }
}

class HeroCard extends StatelessWidget {
  const HeroCard({
    required this.title,
    required this.subtitle,
    this.image,
    this.action,
    this.lowEnd = false,
    super.key,
  });
  final String title;
  final String subtitle;
  final ImageProvider<Object>? image;
  final Widget? action;
  final bool lowEnd;

  @override
  Widget build(BuildContext context) {
    final colors = BeautyTokens.of(context);
    final theme = Theme.of(context).textTheme;
    return ClipRRect(
      borderRadius: BeautyRadii.xl,
      child: Stack(
        children: [
          Positioned.fill(child: ColoredBox(color: colors.plumDeep)),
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
          if (!lowEnd)
            Positioned.fill(
              child: IgnorePointer(
                child: ExcludeSemantics(
                  child: CustomPaint(
                    painter: _GrainPainter(
                      colors.champagne.withValues(alpha: colors.grainOpacity),
                    ),
                  ),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.all(BeautySpacing.space24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (image != null) ...[
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: ArchImage(image: image, width: 100, height: 116),
                  ),
                  const SizedBox(height: BeautySpacing.space12),
                ],
                Text(
                  title,
                  style: theme.headlineMedium?.copyWith(
                    color: colors.onPrimary,
                  ),
                ),
                const SizedBox(height: BeautySpacing.space6),
                Text(
                  subtitle,
                  style: theme.bodyMedium?.copyWith(color: colors.champagne),
                ),
                if (action != null) ...[
                  const SizedBox(height: BeautySpacing.space16),
                  action!,
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _GrainPainter extends CustomPainter {
  const _GrainPainter(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    for (var y = 0; y < size.height; y += 3) {
      for (var x = 0; x < size.width; x += 3) {
        if (((x * 13) ^ (y * 23)) % 7 < 3) {
          canvas.drawCircle(Offset(x.toDouble(), y.toDouble()), .5, paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _GrainPainter oldDelegate) =>
      color != oldDelegate.color;
}

class ConversionCard extends StatelessWidget {
  const ConversionCard({
    required this.title,
    required this.service,
    required this.onPressed,
    super.key,
  });
  final String title;
  final String service;
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) => AppCard(
    onPressed: onPressed,
    child: _CardCopy(title: title, subtitle: service, icon: LucideIcons.link),
  );
}

class BrandCard extends StatelessWidget {
  const BrandCard({
    required this.title,
    required this.subtitle,
    this.image,
    this.onPressed,
    super.key,
  });
  final String title;
  final String subtitle;
  final ImageProvider<Object>? image;
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) => AppCard(
    onPressed: onPressed,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ArchImage(image: image, width: 80, height: 92, small: true),
        const SizedBox(height: BeautySpacing.space8),
        _CardCopy(title: title, subtitle: subtitle),
      ],
    ),
  );
}

class LookTile extends StatelessWidget {
  const LookTile({
    required this.title,
    this.image,
    this.aspectRatio = .8,
    this.onPressed,
    super.key,
  }) : assert(aspectRatio > 0);
  final String title;
  final ImageProvider<Object>? image;
  final double aspectRatio;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => AppCard(
    onPressed: onPressed,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) => ArchImage(
            image: image,
            width: constraints.maxWidth,
            height: constraints.maxWidth / aspectRatio,
          ),
        ),
        const SizedBox(height: BeautySpacing.space8),
        _CardCopy(title: title),
      ],
    ),
  );
}

class StatTile extends StatelessWidget {
  const StatTile({required this.label, required this.value, super.key});
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) => AppCard(
    child: _CardCopy(title: value, subtitle: label),
  );
}

class QuickActionTile extends StatelessWidget {
  const QuickActionTile({
    required this.label,
    required this.icon,
    this.onPressed,
    super.key,
  });
  final String label;
  final IconData icon;
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) => AppCard(
    onPressed: onPressed,
    child: _CardCopy(title: label, icon: icon),
  );
}

class _CardCopy extends StatelessWidget {
  const _CardCopy({required this.title, this.subtitle, this.icon});
  final String title;
  final String? subtitle;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context).textTheme;
    return Row(
      children: [
        if (icon != null) ...[
          ExcludeSemantics(
            child: Icon(icon, color: BeautyTokens.of(context).bronzeText),
          ),
          const SizedBox(width: BeautySpacing.space12),
        ],
        Flexible(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: theme.titleMedium),
              if (subtitle != null) ...[
                const SizedBox(height: BeautySpacing.space4),
                Text(subtitle!, style: theme.bodyMedium),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
