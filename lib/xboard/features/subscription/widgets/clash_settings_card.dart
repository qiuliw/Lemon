import 'package:fl_clash/l10n/l10n.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/views/config/general.dart' show showPortSettings;
import 'package:fl_clash/xboard/ui/lemon_icon.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'home_summary_card.dart';

class ClashSettingsCard extends ConsumerWidget {
  const ClashSettingsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final labels = AppLocalizations.of(context);
    final colors = Theme.of(context).colorScheme;
    final allowLan = ref.watch(
      patchClashConfigProvider.select((settings) => settings.allowLan),
    );
    final port = ref.watch(activeMixedPortProvider) ??
        ref.watch(
            patchClashConfigProvider.select((settings) => settings.mixedPort));
    final autoLaunch = ref.watch(
      appSettingProvider.select((settings) => settings.autoLaunch),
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
              ref.read(patchClashConfigProvider.notifier).updateState(
                    (settings) => settings.copyWith(allowLan: allow),
                  );
            },
          ),
          const Divider(height: 1),
          ListTile(
            contentPadding: EdgeInsets.zero,
            minTileHeight: 48,
            title: Text(labels.proxyPort),
            trailing: Container(
              padding: const EdgeInsetsDirectional.fromSTEB(10, 5, 6, 5),
              decoration: BoxDecoration(
                border: Border.all(color: colors.outlineVariant),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 4,
                children: [
                  Text('$port'),
                  const LemonIcon(LemonGlyph.next, size: 14),
                ],
              ),
            ),
            onTap: showPortSettings,
          ),
          const Divider(height: 1),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            minTileHeight: 48,
            activeThumbColor: colors.surface,
            activeTrackColor: colors.onSurface,
            inactiveThumbColor: colors.onSurfaceVariant,
            inactiveTrackColor: colors.surfaceContainerHigh,
            title: Text(labels.lemonLaunchAtStartup),
            value: autoLaunch,
            onChanged: (enabled) {
              ref.read(appSettingProvider.notifier).updateState(
                    (settings) => settings.copyWith(autoLaunch: enabled),
                  );
            },
          ),
        ],
      ),
    );
  }
}
