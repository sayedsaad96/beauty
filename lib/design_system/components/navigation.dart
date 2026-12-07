import 'dart:math' as math;

import 'package:beauty/design_system/components/app_button.dart';
import 'package:beauty/design_system/components/decorations.dart';
import 'package:beauty/design_system/theme/beauty_tokens.dart';
import 'package:beauty/design_system/tokens/elevation.dart';
import 'package:beauty/design_system/tokens/radii.dart';
import 'package:beauty/design_system/tokens/spacing.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

class AppTopBar extends StatelessWidget implements PreferredSizeWidget {
  const AppTopBar({
    required this.title,
    this.backLabel,
    this.onBack,
    this.actions = const [],
    this.transparent = false,
    super.key,
  });
  final String title;
  final String? backLabel;
  final VoidCallback? onBack;
  final List<Widget> actions;
  final bool transparent;
  @override
  Size get preferredSize => const Size.fromHeight(72);

  @override
  Widget build(BuildContext context) {
    final colors = BeautyTokens.of(context);
    return AppBar(
      title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
      toolbarHeight: preferredSize.height,
      automaticallyImplyLeading: false,
      actions: actions,
      foregroundColor: transparent ? colors.onPrimary : colors.onSurface,
      backgroundColor: transparent ? Colors.transparent : colors.surface,
      elevation: 0,
      scrolledUnderElevation: 0,
      leading: backLabel == null
          ? null
          : AppIconButton(
              semanticLabel: backLabel!,
              icon: const Icon(LucideIcons.arrowLeftDir),
              onPressed: onBack ?? () => Navigator.maybePop(context),
            ),
    );
  }
}

class AppNavigationItem {
  const AppNavigationItem({required this.label, required this.icon});
  final String label;
  final IconData icon;
}

class BottomNavShell extends StatelessWidget {
  const BottomNavShell({
    required this.items,
    required this.selectedIndex,
    required this.onChanged,
    required this.body,
    this.topBar,
    super.key,
  }) : assert(items.length == 5),
       assert(selectedIndex >= 0 && selectedIndex < items.length);
  final List<AppNavigationItem> items;
  final int selectedIndex;
  final ValueChanged<int> onChanged;
  final Widget body;
  final PreferredSizeWidget? topBar;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: topBar,
    body: body,
    bottomNavigationBar: DecoratedBox(
      decoration: BoxDecoration(
        color: BeautyTokens.of(context).surfaceCard,
        boxShadow: BeautyElevation.e2,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const HairlineGold(),
          SafeArea(
            top: false,
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width = constraints.maxWidth;
                final equalWidth = width / items.length;
                final labelWidths = _labelWidths(context);
                return Wrap(
                  alignment: WrapAlignment.center,
                  children: [
                    for (var i = 0; i < items.length; i++)
                      SizedBox(
                        width: math.min(
                          width,
                          math.max(equalWidth, labelWidths[i]),
                        ),
                        child: _NavTile(
                          item: items[i],
                          selected: selectedIndex == i,
                          onPressed: () => onChanged(i),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    ),
  );

  List<double> _labelWidths(BuildContext context) {
    final painter = TextPainter(
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    );
    final widths = <double>[];
    try {
      for (final item in items) {
        painter.text = TextSpan(
          text: item.label,
          style: Theme.of(context).textTheme.labelSmall,
        );
        painter.layout();
        widths.add(
          math.max(
            BeautySpacing.minTouchTarget,
            painter.width + BeautySpacing.space8,
          ),
        );
      }
      return widths;
    } finally {
      painter.dispose();
    }
  }
}

class _NavTile extends StatelessWidget {
  const _NavTile({
    required this.item,
    required this.selected,
    required this.onPressed,
  });
  final AppNavigationItem item;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = BeautyTokens.of(context);
    return Semantics(
      label: item.label,
      button: true,
      selected: selected,
      onTap: onPressed,
      child: ExcludeSemantics(
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onPressed,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: BeautySpacing.minTouchTarget,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  vertical: BeautySpacing.space6,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BeautyRadii.pill,
                        gradient: selected ? colors.navPillGradient : null,
                      ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: BeautySpacing.space10,
                          vertical: BeautySpacing.space4,
                        ),
                        child: Icon(
                          item.icon,
                          color: selected
                              ? colors.onPrimary
                              : colors.onSurfaceVariant,
                        ),
                      ),
                    ),
                    const SizedBox(height: BeautySpacing.space4),
                    Text(
                      item.label,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelSmall,
                    ),
                    const SizedBox(height: BeautySpacing.space4),
                    SizedBox.square(
                      dimension: BeautySpacing.space4,
                      child: selected
                          ? DecoratedBox(
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: colors.champagne,
                              ),
                            )
                          : null,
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
