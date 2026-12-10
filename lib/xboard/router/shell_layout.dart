import 'package:fl_clash/xboard/ui/lemon_theme.dart';
import 'package:fl_clash/xboard/widgets/navigation/desktop_navigation_rail.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class AdaptiveShellLayout extends StatelessWidget {
  const AdaptiveShellLayout({super.key, required this.child});

  final StatefulNavigationShell child;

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

    return child;
  }
}
