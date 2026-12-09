import 'package:beauty/app/router/shells/shell_back_handler.dart';
import 'package:beauty/design_system/components/navigation.dart';
import 'package:beauty/l10n/app_localizations.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

class ModelShell extends StatelessWidget {
  const ModelShell({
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
          AppNavigationItem(
            label: l10n.navModelOpportunities,
            icon: LucideIcons.sparkles,
          ),
          AppNavigationItem(
            label: l10n.navModelApplications,
            icon: LucideIcons.fileCheck,
          ),
          AppNavigationItem(
            label: l10n.navModelPortfolio,
            icon: LucideIcons.camera,
          ),
          AppNavigationItem(
            label: l10n.navModelCollabs,
            icon: LucideIcons.calendar,
          ),
          AppNavigationItem(
            label: l10n.navModelProfile,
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
