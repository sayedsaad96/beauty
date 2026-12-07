import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:beauty/design_system/tokens/typography.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:material_ui/material_ui.dart';

enum WordmarkSize {
  sm(BeautyTypography.wordmarkSm),
  md(BeautyTypography.wordmarkMd),
  lg(BeautyTypography.wordmarkLg);

  const WordmarkSize(this.fontSize);
  final double fontSize;
}

class Wordmark extends StatelessWidget {
  const Wordmark({
    this.size = WordmarkSize.md,
    this.foil = false,
    this.inverse = false,
    super.key,
  });
  final WordmarkSize size;
  final bool foil;
  final bool inverse;
  @override
  Widget build(BuildContext context) {
    final colors = BeautyTokens.of(context);
    final text = Text(
      AppLocalizations.of(context)!.wordmark,
      textDirection: TextDirection.ltr,
      softWrap: false,
      style: BeautyTypography.wordmark(
        size.fontSize,
        color: foil || inverse ? colors.onPrimary : colors.primary,
      ),
    );
    return ExcludeSemantics(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: foil
            ? ShaderMask(
                blendMode: BlendMode.srcIn,
                shaderCallback: colors.foil.createShader,
                child: text,
              )
            : text,
      ),
    );
  }
}

class Sparkle extends StatelessWidget {
  const Sparkle({this.size = 24, super.key});
  final double size;
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: CustomPaint(
      size: Size.square(size),
      painter: _SparklePainter(BeautyTokens.of(context).bronze),
    ),
  );
}

class _SparklePainter extends CustomPainter {
  const _SparklePainter(this.color);
  final Color color;
  @override
  void paint(Canvas canvas, Size size) {
    final x = size.width / 2;
    final y = size.height / 2;
    final path = Path()
      ..moveTo(x, 0)
      ..quadraticBezierTo(x * 1.18, y * .82, x * 2, y)
      ..quadraticBezierTo(x * 1.18, y * 1.18, x, y * 2)
      ..quadraticBezierTo(x * .82, y * 1.18, 0, y)
      ..quadraticBezierTo(x * .82, y * .82, x, 0)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _SparklePainter oldDelegate) =>
      color != oldDelegate.color;
}

class HairlineGold extends StatelessWidget {
  const HairlineGold({super.key});
  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: DecoratedBox(
      decoration: BoxDecoration(gradient: BeautyTokens.of(context).hairline),
      child: const SizedBox(height: 1, width: double.infinity),
    ),
  );
}

class Ornament extends StatelessWidget {
  const Ornament({super.key});
  @override
  Widget build(BuildContext context) => const ExcludeSemantics(
    child: Row(
      children: [
        Expanded(child: HairlineGold()),
        SizedBox(width: BeautySpacing.space8),
        Sparkle(size: 12),
        SizedBox(width: BeautySpacing.space8),
        Expanded(child: HairlineGold()),
      ],
    ),
  );
}

class ArchImage extends StatelessWidget {
  const ArchImage({
    this.image,
    required this.width,
    required this.height,
    this.small = false,
    super.key,
  });
  final ImageProvider<Object>? image;
  final double width;
  final double height;
  final bool small;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: ClipRRect(
      borderRadius: small ? BeautyRadii.archSm(width) : BeautyRadii.arch(width),
      child: SizedBox(
        width: width,
        height: height,
        child: image == null
            ? DecoratedBox(
                decoration: BoxDecoration(
                  color: BeautyTokens.of(context).surfaceAccent,
                ),
              )
            : Image(
                image: image!,
                fit: BoxFit.cover,
                excludeFromSemantics: true,
              ),
      ),
    ),
  );
}
