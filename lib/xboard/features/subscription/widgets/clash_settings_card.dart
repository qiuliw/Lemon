import 'package:fl_clash/l10n/l10n.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/views/config/general.dart' show PortItem;
import 'package:fl_clash/xboard/ui/lemon_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'home_summary_card.dart';

class ClashSettingsCard extends ConsumerWidget {
  const ClashSettingsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final labels = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final allowLan = ref.watch(
      patchClashConfigProvider.select((settings) => settings.allowLan),
    );
    final port = ref.watch(
      patchClashConfigProvider.select((settings) => settings.mixedPort),
    );
    return HomeSummaryCard(
      title: labels.lemonClashSettings,
      child: Column(
        children: [
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            minTileHeight: 48,
            activeThumbColor: colors.surface,
            activeTrackColor: colors.onSurface,
            inactiveThumbColor: colors.onSurfaceVariant,
            inactiveTrackColor: colors.surfaceContainerHigh,
            title: Text(labels.lemonLanConnection),
            value: allowLan,
            onChanged: (allow) {
              ref
                  .read(patchClashConfigProvider.notifier)
                  .update((settings) => settings.copyWith(allowLan: allow));
            },
          ),
          const Divider(height: 1),
          ListTile(
            contentPadding: EdgeInsets.zero,
            minTileHeight: 48,
            title: Text(labels.proxyPort),
            trailing: Container(
              constraints: const BoxConstraints(minWidth: 88, minHeight: 36),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                border: Border.all(color: colors.outlineVariant),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Center(
                widthFactor: 1,
                heightFactor: 1,
                child: Text(
                  '$port',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            onTap: () => const PortItem().handleShowPortForm(context),
          ),
          if (isLemonDesktop(theme.platform)) ...[
            const Divider(height: 1),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              minTileHeight: 48,
              activeThumbColor: colors.surface,
              activeTrackColor: colors.onSurface,
              inactiveThumbColor: colors.onSurfaceVariant,
              inactiveTrackColor: colors.surfaceContainerHigh,
              title: Text(labels.lemonLaunchAtStartup),
              value: ref.watch(
                appSettingProvider.select((settings) => settings.autoLaunch),
              ),
              onChanged: (enabled) {
                ref
                    .read(appSettingProvider.notifier)
                    .update(
                      (settings) => settings.copyWith(autoLaunch: enabled),
                    );
              },
            ),
          ],
        ],
      ),
    );
  }
}
