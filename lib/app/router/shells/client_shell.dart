import 'package:beauty/app/router/shells/shell_back_handler.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

class ClientShell extends StatelessWidget {
  const ClientShell({
    required this.navigationShell,
    required this.branchNavigatorKeys,
    this.onSystemExit,
    super.key,
  });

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
          AppNavigationItem(label: l10n.navClientHome, icon: LucideIcons.house),
          AppNavigationItem(
            label: l10n.navClientExplore,
            icon: LucideIcons.search,
          ),
          AppNavigationItem(
            label: l10n.navClientBookings,
            icon: LucideIcons.calendar,
          ),
          AppNavigationItem(
            label: l10n.navClientSaves,
            icon: LucideIcons.bookmark,
          ),
          AppNavigationItem(
            label: l10n.navClientAccount,
            icon: LucideIcons.user,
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
