import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/form_fields.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

class AppBottomSheet extends StatelessWidget {
  const AppBottomSheet({
    required this.title,
    this.subtitle,
    required this.child,
    super.key,
  });
  final String title;
  final String? subtitle;
  final Widget child;

  static Future<T?> show<T>(
    BuildContext context, {
    required String title,
    String? subtitle,
    required Widget child,
  }) => showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    requestFocus: true,
    showDragHandle: true,
    shape: const RoundedRectangleBorder(borderRadius: BeautyRadii.sheet),
    backgroundColor: BeautyTokens.of(context).surfaceCard,
    builder: (_) =>
        AppBottomSheet(title: title, subtitle: subtitle, child: child),
  );

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        BeautySpacing.gutter,
        BeautySpacing.space8,
        BeautySpacing.gutter,
        BeautySpacing.space24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Semantics(
            header: true,
            child: Text(
              title,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: BeautySpacing.space4),
            Text(subtitle!),
          ],
          const SizedBox(height: BeautySpacing.space16),
          child,
        ],
      ),
    ),
  );
}

class ConfirmDialog extends StatefulWidget {
  const ConfirmDialog({
    required this.title,
    required this.message,
    required this.confirmLabel,
    required this.cancelLabel,
    this.reasonLabel,
    this.destructive = false,
    super.key,
  });
  final String title;
  final String message;
  final String confirmLabel;
  final String cancelLabel;
  final String? reasonLabel;
  final bool destructive;

  /// Returns the trimmed reason, or an empty string for a confirmed action without a reason field.
  static Future<String?> show(
    BuildContext context, {
    required String title,
    required String message,
    required String confirmLabel,
    required String cancelLabel,
    String? reasonLabel,
    bool destructive = false,
  }) => showDialog<String>(
    context: context,
    traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop,
    builder: (_) => ConfirmDialog(
      title: title,
      message: message,
      confirmLabel: confirmLabel,
      cancelLabel: cancelLabel,
      reasonLabel: reasonLabel,
      destructive: destructive,
    ),
  );

  @override
  State<ConfirmDialog> createState() => _ConfirmDialogState();
}

class _ConfirmDialogState extends State<ConfirmDialog> {
  String _reason = '';

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    scrollable: true,
    content: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(widget.message),
        if (widget.reasonLabel != null) ...[
          const SizedBox(height: BeautySpacing.space16),
          AppTextField(
            label: widget.reasonLabel!,
            onChanged: (value) => setState(() => _reason = value.trim()),
          ),
        ],
      ],
    ),
    actions: [
      AppButton(
        label: widget.cancelLabel,
        variant: AppButtonVariant.ghost,
        onPressed: () => Navigator.pop(context),
      ),
      AppButton(
        label: widget.confirmLabel,
        variant: widget.destructive
            ? AppButtonVariant.destructive
            : AppButtonVariant.primary,
        onPressed: widget.reasonLabel != null && _reason.isEmpty
            ? null
            : () => Navigator.pop(context, _reason),
      ),
    ],
  );
}

class Lightbox extends StatelessWidget {
  const Lightbox({
    required this.content,
    required this.description,
    required this.closeLabel,
    super.key,
  });
  final Widget content;
  final String description;
  final String closeLabel;

  static Future<void> show(
    BuildContext context, {
    required Widget content,
    required String description,
    required String closeLabel,
  }) => showDialog<void>(
    context: context,
    traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop,
    builder: (_) => Lightbox(
      content: content,
      description: description,
      closeLabel: closeLabel,
    ),
  );

  @override
  Widget build(BuildContext context) => Dialog(
    backgroundColor: BeautyTokens.of(context).plumDeep,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: IconTheme(
            data: IconThemeData(color: BeautyTokens.of(context).onPrimary),
            child: AppIconButton(
              semanticLabel: closeLabel,
              icon: const Icon(LucideIcons.x),
              onPressed: () => Navigator.pop(context),
            ),
          ),
        ),
        Flexible(
          child: Padding(
            padding: const EdgeInsets.all(BeautySpacing.space16),
            child: Semantics(
              image: true,
              label: description,
              child: InteractiveViewer(child: ExcludeSemantics(child: content)),
            ),
          ),
        ),
      ],
    ),
  );
}
