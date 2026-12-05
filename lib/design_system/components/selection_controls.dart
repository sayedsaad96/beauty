import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:material_ui/material_ui.dart';

class AppFilterChip extends StatelessWidget {
  const AppFilterChip({
    required this.label,
    this.selected = false,
    this.onPressed,
    super.key,
  });
  final String label;
  final bool selected;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => _Option(
    label: label,
    selected: selected,
    onPressed: onPressed,
    radius: BeautyRadii.pill,
  );
}

class ChoiceTile extends StatelessWidget {
  const ChoiceTile({
    required this.label,
    this.subtitle,
    this.selected = false,
    this.onPressed,
    super.key,
  });
  final String label;
  final String? subtitle;
  final bool selected;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: _Option(
      label: label,
      subtitle: subtitle,
      selected: selected,
      onPressed: onPressed,
      radius: BeautyRadii.lg,
    ),
  );
}

class SegmentedTabs<T> extends StatelessWidget {
  const SegmentedTabs({
    required this.options,
    required this.value,
    this.onChanged,
    super.key,
  });
  final Map<T, String> options;
  final T value;
  final ValueChanged<T>? onChanged;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: BeautySpacing.space4,
    runSpacing: BeautySpacing.space4,
    children: [
      for (final entry in options.entries)
        _Option(
          label: entry.value,
          selected: entry.key == value,
          radius: BeautyRadii.md,
          onPressed: onChanged == null ? null : () => onChanged!(entry.key),
        ),
    ],
  );
}

class DatePill extends StatelessWidget {
  const DatePill({
    required this.label,
    this.subtitle,
    this.selected = false,
    this.onPressed,
    super.key,
  });
  final String label;
  final String? subtitle;
  final bool selected;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => _Option(
    label: label,
    subtitle: subtitle,
    selected: selected,
    onPressed: onPressed,
    radius: BeautyRadii.pill,
  );
}

class TimeSlotChip extends StatelessWidget {
  const TimeSlotChip({
    required this.label,
    this.selected = false,
    this.available = true,
    this.onPressed,
    super.key,
  });
  final String label;
  final bool selected;
  final bool available;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => _Option(
    label: label,
    selected: selected,
    onPressed: available ? onPressed : null,
    struck: !available,
    radius: BeautyRadii.md,
  );
}

class _Option extends StatelessWidget {
  const _Option({
    required this.label,
    required this.selected,
    required this.radius,
    required this.onPressed,
    this.subtitle,
    this.struck = false,
  });
  final String label;
  final bool selected;
  final BorderRadius radius;
  final VoidCallback? onPressed;
  final String? subtitle;
  final bool struck;

  @override
  Widget build(BuildContext context) {
    final colors = BeautyTokens.of(context);
    final enabled = onPressed != null;
    final foreground = !enabled
        ? colors.disabledFg
        : selected
        ? colors.onPrimary
        : colors.onSurface;
    return Semantics(
      button: true,
      selected: selected,
      enabled: enabled,
      label: subtitle == null ? label : '$label، $subtitle',
      onTap: onPressed,
      child: ExcludeSemantics(
        child: Material(
          color: !enabled
              ? colors.disabledBg
              : selected
              ? colors.primary
              : colors.surfaceCard,
          shape: RoundedRectangleBorder(
            borderRadius: radius,
            side: BorderSide(
              color: selected && enabled ? colors.primary : colors.outline,
            ),
          ),
          child: InkWell(
            onTap: onPressed,
            borderRadius: radius,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minWidth: BeautySpacing.minTouchTarget,
                minHeight: BeautySpacing.minTouchTarget,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: BeautySpacing.space12,
                  vertical: BeautySpacing.space8,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      label,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: foreground,
                        decoration: struck ? TextDecoration.lineThrough : null,
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.labelSmall
                            ?.copyWith(color: foreground),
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
