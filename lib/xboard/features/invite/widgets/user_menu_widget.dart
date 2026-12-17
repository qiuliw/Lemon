import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/views/config/general.dart' show showPortSettings;
import 'package:fl_clash/xboard/features/auth/providers/xboard_user_provider.dart';
import 'package:fl_clash/xboard/features/invite/dialogs/theme_dialog.dart';
import 'package:fl_clash/xboard/features/invite/dialogs/logout_dialog.dart';
import 'package:go_router/go_router.dart';

class UserMenuWidget extends ConsumerWidget {
  const UserMenuWidget({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isAuthenticated = ref.watch(
      xboardUserProvider.select((user) => user.isAuthenticated),
    );
    return PopupMenuButton<String>(
      icon: const Icon(Icons.person),
      tooltip: appLocalizations.userCenter,
      onSelected: (value) {
        if (value == 'real_name') {
          context.pushNamed('real_name');
        } else if (value == 'theme') {
          _showThemeDialog(context);
        } else if (value == 'proxy_port') {
          showPortSettings();
        } else if (value == 'about') {
          context.pushNamed('about');
        } else if (value == 'logout') {
          _showLogoutDialog(context);
        }
      },
      itemBuilder: (BuildContext context) => [
        if (isAuthenticated)
          const PopupMenuItem<String>(
            value: 'real_name',
            child: Row(
              children: [
                Icon(Icons.verified_user_outlined),
                SizedBox(width: 8),
                Text('实名认证'),
              ],
            ),
          ),
        PopupMenuItem<String>(
          value: 'theme',
          child: Row(
            children: [
              const Icon(Icons.brightness_6),
              const SizedBox(width: 8),
              Text(appLocalizations.switchTheme),
            ],
          ),
        ),
        PopupMenuItem<String>(
          value: 'proxy_port',
          child: Row(
            children: [
              const Icon(Icons.adjust_outlined),
              const SizedBox(width: 8),
              Text(appLocalizations.proxyPort),
            ],
          ),
        ),
        PopupMenuItem<String>(
          value: 'about',
          child: Row(
            children: [
              const Icon(Icons.info_outline),
              const SizedBox(width: 8),
              Text(appLocalizations.about),
            ],
          ),
        ),
        const PopupMenuDivider(),
        PopupMenuItem<String>(
          value: 'logout',
          child: Row(
            children: [
              const Icon(Icons.logout, color: Colors.red),
              const SizedBox(width: 8),
              Text(appLocalizations.logout, style: const TextStyle(color: Colors.red)),
            ],
          ),
        ),
      ],
    );
  }

  void _showThemeDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => const ThemeDialog(),
    );
  }

  void _showLogoutDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (context) => const LogoutDialog(),
    );
  }
}
