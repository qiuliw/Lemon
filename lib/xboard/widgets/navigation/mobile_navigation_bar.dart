import 'package:fl_clash/l10n/l10n.dart';
import 'package:fl_clash/xboard/ui/lemon_theme.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/navigation_dock.dart';

import 'navigation_glyphs.dart';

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
    return ColoredBox(
      color: LemonHomeBackdrop.dockColor(context),
      child: NavigationDock(
        selectedIndex: selectedIndex,
        onSelected: onDestinationSelected,
        destinations: [
          NavigationDockDestination(
            glyph: LemonNavigationGlyphs.home,
            label: labels.xboardHome,
          ),
          NavigationDockDestination(
            glyph: LemonNavigationGlyphs.invite,
            label: labels.invite,
          ),
        ],
      ),
    );
  }
}
