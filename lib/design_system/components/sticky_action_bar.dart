import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:material_ui/material_ui.dart';

class StickyActionBar extends StatelessWidget {
  const StickyActionBar({
    required this.price,
    required this.label,
    this.onPressed,
    this.loading = false,
    super.key,
  });
  final Widget price;
  final String label;
  final VoidCallback? onPressed;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final colors = BeautyTokens.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.surfaceCard,
        border: Border(top: BorderSide(color: colors.divider)),
      ),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.all(BeautySpacing.space16),
        child: SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: BeautySpacing.space12,
            runSpacing: BeautySpacing.space8,
            children: [
              price,
              AppButton(label: label, onPressed: onPressed, loading: loading),
            ],
          ),
        ),
      ),
    );
  }
}
