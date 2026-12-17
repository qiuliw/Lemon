import 'package:fl_clash/xboard/ui/lemon_theme.dart';
import 'package:fl_clash/xboard/widgets/navigation/desktop_navigation_rail.dart';
import 'package:fl_clash/xboard/widgets/navigation/mobile_navigation_bar.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:prism_ui/liquid_glass.dart';

class AdaptiveShellLayout extends StatelessWidget {
  const AdaptiveShellLayout({super.key, required this.child});

  final StatefulNavigationShell child;

  static const _mobileBranches = [0, 3];

  void _selectBranch(int index) {
    child.goBranch(index, initialLocation: true);
  }

  @override
  Widget build(BuildContext context) {
    if (isLemonDesktop(Theme.of(context).platform)) {
      return Row(
        children: [
          DesktopNavigationRail(
            selectedIndex: child.currentIndex,
            onDestinationSelected: _selectBranch,
          ),
          Expanded(child: child),
        ],
      );
    }

    final index = _mobileBranches.indexOf(child.currentIndex);
    return LiquidGlassScope(
      enabled: index >= 0,
      quality: LiquidGlassQuality.standard,
      child: LiquidGlassHost(
        enabled: index >= 0,
        child: Scaffold(
          extendBody: true,
          body: child,
          bottomNavigationBar: index < 0
              ? null
              : MobileNavigationBar(
                  selectedIndex: index,
                  onDestinationSelected: (tab) =>
                      _selectBranch(_mobileBranches[tab]),
                ),
        ),
      ),
    );
  }
}
