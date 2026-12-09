import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Handles Android back navigation inside a 5-tab [StatefulNavigationShell]:
/// 1. Pop the active tab's nested navigator if it has pushed routes.
/// 2. Otherwise switch back to the first tab (index 0).
/// 3. At the root of the first tab, exit the app via [onSystemExit].
class ShellBackHandler extends StatelessWidget {
  const ShellBackHandler({
    required this.navigationShell,
    required this.branchNavigatorKeys,
    required this.child,
    this.onSystemExit,
    super.key,
  });

  final StatefulNavigationShell navigationShell;
  final List<GlobalKey<NavigatorState>> branchNavigatorKeys;
  final Widget child;
  final VoidCallback? onSystemExit;

  void _handleBack() {
    final index = navigationShell.currentIndex;
    if (index >= 0 && index < branchNavigatorKeys.length) {
      final branchNavigator = branchNavigatorKeys[index].currentState;
      if (branchNavigator != null && branchNavigator.canPop()) {
        branchNavigator.pop();
        return;
      }
    }
    if (index != 0) {
      navigationShell.goBranch(0);
      return;
    }
    if (onSystemExit != null) {
      onSystemExit!();
    } else {
      SystemNavigator.pop();
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) {
      if (didPop) return;
      _handleBack();
    },
    child: child,
  );
}
