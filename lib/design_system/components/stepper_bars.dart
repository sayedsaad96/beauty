import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:material_ui/material_ui.dart';

class StepperBars extends StatelessWidget {
  const StepperBars({
    required this.labels,
    required this.currentStep,
    super.key,
  }) : assert(labels.length > 0),
       assert(currentStep >= 0 && currentStep < labels.length);
  final List<String> labels;
  final int currentStep;

  @override
  Widget build(BuildContext context) {
    final colors = BeautyTokens.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ExcludeSemantics(
          child: Row(
            children: [
              for (var index = 0; index < labels.length; index++) ...[
                if (index != 0) const SizedBox(width: BeautySpacing.space4),
                Expanded(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BeautyRadii.pill,
                      color: index <= currentStep
                          ? colors.primary
                          : colors.divider,
                    ),
                    child: const SizedBox(height: BeautySpacing.space4),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: BeautySpacing.space8),
        Semantics(
          value: '${currentStep + 1}/${labels.length}',
          child: Text(labels[currentStep]),
        ),
      ],
    );
  }
}
