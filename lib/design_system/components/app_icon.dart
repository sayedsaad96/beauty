import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

enum AppIconName {
  back,
  forward,
  chevron,
  close,
  home,
  search,
  calendar,
  person,
  check,
  heart,
  bell,
  info,
  warning,
}

class AppIcon extends StatelessWidget {
  const AppIcon(this.name, {this.semanticLabel, this.size, super.key});
  final AppIconName name;
  final String? semanticLabel;
  final double? size;

  @override
  Widget build(BuildContext context) {
    final icon = switch (name) {
      AppIconName.back => LucideIcons.arrowLeftDir,
      AppIconName.forward => LucideIcons.arrowRightDir,
      AppIconName.chevron => LucideIcons.chevronRightDir,
      AppIconName.close => LucideIcons.x,
      AppIconName.home => LucideIcons.house,
      AppIconName.search => LucideIcons.search,
      AppIconName.calendar => LucideIcons.calendar,
      AppIconName.person => LucideIcons.user,
      AppIconName.check => LucideIcons.check,
      AppIconName.heart => LucideIcons.heart,
      AppIconName.bell => LucideIcons.bell,
      AppIconName.info => LucideIcons.info,
      AppIconName.warning => LucideIcons.triangleAlert,
    };
    return Icon(icon, size: size, semanticLabel: semanticLabel);
  }
}
