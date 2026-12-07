import 'dart:async';

import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:flutter/semantics.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

enum AppToastTone { success, warning, danger, neutral }

class AppToast extends StatelessWidget {
  const AppToast({
    required this.message,
    this.tone = AppToastTone.neutral,
    super.key,
  });
  final String message;
  final AppToastTone tone;

  static void show(
    BuildContext context,
    String message, {
    AppToastTone tone = AppToastTone.neutral,
  }) {
    final messenger = ScaffoldMessenger.of(context);
    messenger.showSnackBar(
      SnackBar(
        content: AppToast(message: message, tone: tone),
        backgroundColor: Colors.transparent,
        elevation: 0,
        behavior: SnackBarBehavior.floating,
        padding: EdgeInsets.zero,
      ),
    );
    unawaited(
      SemanticsService.sendAnnouncement(
        View.of(context),
        message,
        Directionality.of(context),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = BeautyTokens.of(context);
    final (background, foreground, icon) = switch (tone) {
      AppToastTone.success => (
        colors.successContainer,
        colors.success,
        LucideIcons.circleCheck,
      ),
      AppToastTone.warning => (
        colors.warningContainer,
        colors.warning,
        LucideIcons.triangleAlert,
      ),
      AppToastTone.danger => (
        colors.dangerContainer,
        colors.danger,
        LucideIcons.circleAlert,
      ),
      AppToastTone.neutral => (
        colors.plumDeep,
        colors.onPrimary,
        LucideIcons.info,
      ),
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        borderRadius: BeautyRadii.lg,
      ),
      child: Padding(
        padding: const EdgeInsets.all(BeautySpacing.space16),
        child: Row(
          children: [
            ExcludeSemantics(child: Icon(icon, color: foreground)),
            const SizedBox(width: BeautySpacing.space12),
            Flexible(
              child: Text(
                message,
                style: Theme.of(context).textTheme.bodyMedium
                    ?.copyWith(color: foreground),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
