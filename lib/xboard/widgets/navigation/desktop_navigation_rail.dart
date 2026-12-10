import 'package:fl_clash/l10n/l10n.dart';
import 'package:fl_clash/xboard/features/invite/widgets/user_menu_widget.dart';
import 'package:fl_clash/xboard/features/online_support/providers/chat_provider.dart';
import 'package:fl_clash/xboard/features/online_support/services/service_config.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:prism_ui/sidebar.dart';

import 'navigation_glyphs.dart';

class DesktopNavigationRail extends ConsumerStatefulWidget {
  const DesktopNavigationRail({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  @override
  ConsumerState<DesktopNavigationRail> createState() =>
      _DesktopNavigationRailState();
}

class _DesktopNavigationRailState extends ConsumerState<DesktopNavigationRail> {
  bool _expanded = true;

  @override
  Widget build(BuildContext context) {
    final canExpand = MediaQuery.sizeOf(context).width >= 820;
    final labels = AppLocalizations.of(context);
    final hasSupport =
        CustomerSupportServiceConfig.apiBaseUrl != null &&
        CustomerSupportServiceConfig.wsBaseUrl != null;
    final unread = hasSupport
        ? ref.watch(chatProvider.select((state) => state.unreadCount))
        : 0;
    return ColoredBox(
      color: Theme.of(context).scaffoldBackgroundColor,
      child: Column(
        children: [
          Expanded(
            child: NavigationSidebar(
              expanded: canExpand && _expanded,
              selectedIndex: widget.selectedIndex,
              onSelected: widget.onDestinationSelected,
              onToggle: canExpand
                  ? () => setState(() => _expanded = !_expanded)
                  : null,
              destinations: [
                SidebarDestination(
                  glyph: LemonNavigationGlyphs.home,
                  label: labels.xboardHome,
                ),
                SidebarDestination(
                  glyph: LemonNavigationGlyphs.plans,
                  label: labels.xboardPlanInfo,
                ),
                SidebarDestination(
                  glyph: unread > 0
                      ? LemonNavigationGlyphs.supportUnread
                      : LemonNavigationGlyphs.support,
                  label: unread > 0
                      ? '${labels.onlineSupport} ($unread)'
                      : labels.onlineSupport,
                ),
                SidebarDestination(
                  glyph: LemonNavigationGlyphs.invite,
                  label: labels.invite,
                ),
              ],
            ),
          ),
          const SafeArea(
            top: false,
            child: Padding(
              padding: EdgeInsets.fromLTRB(8, 4, 8, 10),
              child: UserMenuWidget(),
            ),
          ),
        ],
      ),
    );
  }
}
