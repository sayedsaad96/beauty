import 'package:beauty/app/router/shells/shell_back_handler.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

class BusinessShell extends StatelessWidget {
  const BusinessShell({
    required this.isBeautyCenter,
    required this.navigationShell,
    required this.branchNavigatorKeys,
    this.onSystemExit,
    super.key,
  });

  final bool isBeautyCenter;
  final StatefulNavigationShell navigationShell;
  final List<GlobalKey<NavigatorState>> branchNavigatorKeys;
  final VoidCallback? onSystemExit;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return ShellBackHandler(
      navigationShell: navigationShell,
      branchNavigatorKeys: branchNavigatorKeys,
      onSystemExit: onSystemExit,
      child: BottomNavShell(
        items: [
          AppNavigationItem(
            label: l10n.navBusinessOverview,
            icon: LucideIcons.house,
          ),
          AppNavigationItem(
            label: l10n.navBusinessCalendar,
            icon: LucideIcons.calendar,
          ),
          AppNavigationItem(
            label: isBeautyCenter
                ? l10n.navBusinessBranches
                : l10n.navBusinessPortfolio,
            icon: isBeautyCenter ? LucideIcons.building2 : LucideIcons.image,
          ),
          AppNavigationItem(
            label: l10n.navBusinessCollabs,
            icon: LucideIcons.sparkles,
          ),
          AppNavigationItem(
            label: l10n.navBusinessMore,
            icon: LucideIcons.ellipsis,
          ),
        ],
        selectedIndex: navigationShell.currentIndex,
        onChanged: (index) => navigationShell.goBranch(
          index,
          initialLocation: index == navigationShell.currentIndex,
        ),
        body: navigationShell,
      ),
    );
  }
}
