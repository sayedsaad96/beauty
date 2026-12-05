import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:material_ui/material_ui.dart';

enum AppButtonVariant { primary, secondary, outline, nude, destructive, ghost }

enum AppButtonSize { md, sm }

class AppButton extends StatefulWidget {
  const AppButton({
    required this.label,
    this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.size = AppButtonSize.md,
    this.loading = false,
    this.icon,
    super.key,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final AppButtonSize size;
  final bool loading;
  final Widget? icon;

  @override
  State<AppButton> createState() => _AppButtonState();
}

class _AppButtonState extends State<AppButton> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final colors = BeautyTokens.of(context);
    final enabled = widget.onPressed != null && !widget.loading;
    final (background, foreground, gradient, border) = enabled
        ? switch (widget.variant) {
            AppButtonVariant.primary => (
              colors.primary,
              colors.onPrimary,
              colors.primaryButtonGradient,
              null,
            ),
            AppButtonVariant.secondary => (
              colors.secondary,
              colors.onSecondary,
              colors.secondaryButtonGradient,
              null,
            ),
            AppButtonVariant.outline => (
              Colors.transparent,
              colors.primary,
              null,
              colors.outline,
            ),
            AppButtonVariant.nude => (
              colors.surfaceAccent,
              colors.bronzeText,
              null,
              null,
            ),
            AppButtonVariant.destructive => (
              colors.danger,
              colors.onSecondary,
              null,
              null,
            ),
            AppButtonVariant.ghost => (
              Colors.transparent,
              colors.primary,
              null,
              null,
            ),
          }
        : (colors.disabledBg, colors.disabledFg, null, null);
    final small = widget.size == AppButtonSize.sm;
    final action = enabled ? widget.onPressed : null;
    return Semantics(
      button: true,
      enabled: enabled,
      focusable: enabled,
      focused: enabled && _focused,
      label: widget.label,
      onTap: action,
      child: ExcludeSemantics(
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: action,
            onFocusChange: (focused) => setState(() => _focused = focused),
            borderRadius: BeautyRadii.lg,
            child: Container(
              constraints: const BoxConstraints(
                minHeight: BeautySpacing.minTouchTarget,
                minWidth: BeautySpacing.minTouchTarget,
              ),
              padding: EdgeInsets.symmetric(
                vertical: small ? BeautySpacing.space4 : 0,
              ),
              child: Ink(
                decoration: BoxDecoration(
                  color: background,
                  gradient: gradient,
                  borderRadius: BeautyRadii.lg,
                  border: enabled && _focused
                      ? Border.all(
                          color: colors.focusRingColor,
                          width: colors.focusRingWidth,
                        )
                      : border == null
                      ? null
                      : Border.all(color: border),
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: small ? 40 : BeautySpacing.minTouchTarget,
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: BeautySpacing.space16,
                      vertical: BeautySpacing.space8,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (widget.loading || widget.icon != null) ...[
                          if (widget.loading)
                            SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(
                                value: MediaQuery.disableAnimationsOf(context)
                                    ? 0.35
                                    : null,
                                strokeWidth: 2,
                                color: foreground,
                              ),
                            )
                          else
                            IconTheme.merge(
                              data: IconThemeData(color: foreground),
                              child: widget.icon!,
                            ),
                          const SizedBox(width: BeautySpacing.space8),
                        ],
                        Flexible(
                          child: Text(
                            widget.label,
                            textAlign: TextAlign.center,
                            style: Theme.of(context).textTheme.labelLarge
                                ?.copyWith(color: foreground),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AppIconButton extends StatelessWidget {
  const AppIconButton({
    required this.semanticLabel,
    required this.icon,
    this.onPressed,
    super.key,
  });
  final String semanticLabel;
  final Widget icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
    tooltip: semanticLabel,
    constraints: const BoxConstraints.tightFor(
      width: BeautySpacing.minTouchTarget,
      height: BeautySpacing.minTouchTarget,
    ),
    icon: ExcludeSemantics(child: icon),
    onPressed: onPressed,
  );
}
