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
      AppIconName.back => Icons.arrow_back_rounded,
      AppIconName.forward => Icons.arrow_forward_rounded,
      AppIconName.chevron => Icons.chevron_right_rounded,
      AppIconName.close => Icons.close_rounded,
      AppIconName.home => Icons.home_outlined,
      AppIconName.search => Icons.search_rounded,
      AppIconName.calendar => Icons.calendar_month_outlined,
      AppIconName.person => Icons.person_outline_rounded,
      AppIconName.check => Icons.check_rounded,
      AppIconName.heart => Icons.favorite_border_rounded,
      AppIconName.bell => Icons.notifications_none_rounded,
      AppIconName.info => Icons.info_outline_rounded,
      AppIconName.warning => Icons.warning_amber_rounded,
    };
    return Icon(icon, size: size, semanticLabel: semanticLabel);
  }
}
