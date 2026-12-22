import 'package:fl_clash/common/app_localizations.dart';
import 'package:fl_clash/l10n/l10n.dart';
import 'package:fl_clash/xboard/ui/lemon_icon.dart';
import 'package:fl_clash/xboard/features/online_support/providers/chat_provider.dart';
import 'package:fl_clash/xboard/features/online_support/services/service_config.dart';
import 'package:fl_clash/xboard/features/shared/shared.dart';
import 'package:fl_clash/xboard/features/invite/widgets/user_menu_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 桌面端侧边导航栏
class DesktopNavigationRail extends ConsumerWidget {
  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  const DesktopNavigationRail({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final supportConfigured =
        CustomerSupportServiceConfig.apiBaseUrl != null &&
        CustomerSupportServiceConfig.wsBaseUrl != null;
    final unreadCount = supportConfigured
        ? ref.watch(chatProvider.select((state) => state.unreadCount))
        : 0;
    final colorScheme = Theme.of(context).colorScheme;

    return Container(
      width: 88,
      decoration: BoxDecoration(
        color: colorScheme.surfaceContainer,
        border: BorderDirectional(
          end: BorderSide(color: colorScheme.outlineVariant),
        ),
      ),
      child: Column(
        children: [
          const SizedBox(height: 24),

          // 导航项
          Expanded(
            child: _buildNavigationItems(context, colorScheme, unreadCount),
          ),

          // 底部功能区
          _buildBottomActions(colorScheme),
        ],
      ),
    );
  }

  /// 分隔线
  Widget _buildDivider(ColorScheme colorScheme) {
    return Container(width: 40, height: 1, color: colorScheme.outlineVariant);
  }

  /// 导航项
  Widget _buildNavigationItems(
    BuildContext context,
    ColorScheme colorScheme,
    int unreadCount,
  ) {
    final currentAppLocalizations = AppLocalizations.of(context);

    return NavigationRail(
      backgroundColor: Colors.transparent,
      selectedIndex: selectedIndex,
      extended: false,
      labelType: NavigationRailLabelType.all,
      scrollable: true,
      useIndicator: false,
      selectedIconTheme: IconThemeData(color: colorScheme.onSurface, size: 26),
      selectedLabelTextStyle: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: colorScheme.onSurface,
      ),
      unselectedIconTheme: IconThemeData(
        color: colorScheme.onSurfaceVariant,
        size: 24,
      ),
      unselectedLabelTextStyle: TextStyle(
        fontSize: 11,
        color: colorScheme.onSurfaceVariant,
      ),
      destinations: [
        NavigationRailDestination(
          icon: const LemonIcon(LemonGlyph.homeOutline),
          selectedIcon: const LemonIcon(LemonGlyph.home),
          label: Text(currentAppLocalizations.xboardHome),
        ),
        NavigationRailDestination(
          icon: const Icon(Icons.shopping_bag_outlined),
          selectedIcon: const Icon(Icons.shopping_bag),
          label: Text(currentAppLocalizations.xboardPlans),
        ),
        NavigationRailDestination(
          icon: _buildIconWithBadge(
            const Icon(Icons.support_agent_outlined),
            unreadCount,
          ),
          selectedIcon: _buildIconWithBadge(
            const Icon(Icons.support_agent),
            unreadCount,
          ),
          label: Text(currentAppLocalizations.onlineSupport),
        ),
        NavigationRailDestination(
          icon: const Icon(Icons.people_outline),
          selectedIcon: const Icon(Icons.people),
          label: Text(currentAppLocalizations.invite),
        ),
      ],
      onDestinationSelected: onDestinationSelected,
    );
  }

  /// 底部功能区
  Widget _buildBottomActions(ColorScheme colorScheme) {
    return Column(
      children: [
        const SizedBox(height: 8),
        _buildDivider(colorScheme),
        const SizedBox(height: 16),
        const UserMenuWidget(),
        const SizedBox(height: 16),
      ],
    );
  }

  /// 带未读标记的图标
  Widget _buildIconWithBadge(Widget icon, int count) {
    if (count == 0) return icon;

    return BadgeIcon(icon: icon, count: count);
  }
}
