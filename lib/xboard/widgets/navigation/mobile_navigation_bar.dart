import 'package:fl_clash/l10n/l10n.dart';
import 'package:fl_clash/widgets/navigation_bar_theme.dart';
import 'package:flutter/material.dart';

class MobileNavigationBar extends StatelessWidget {
  const MobileNavigationBar({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  @override
  Widget build(BuildContext context) {
    final labels = AppLocalizations.of(context);
    return NavigationBarTheme(
      data: CommonNavigationBarTheme(context),
      child: NavigationBar(
        selectedIndex: selectedIndex,
        onDestinationSelected: onDestinationSelected,
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.home),
            label: labels.xboardHome,
          ),
          NavigationDestination(
            icon: const Icon(Icons.people),
            label: labels.invite,
          ),
        ],
      ),
    );
  }
}
