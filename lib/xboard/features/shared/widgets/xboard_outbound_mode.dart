import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/xboard/ui/connected_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:fl_clash/xboard/services/services.dart';
import 'package:fl_clash/xboard/core/core.dart';
import 'tun_introduction_dialog.dart';
import 'package:fl_clash/l10n/l10n.dart';

// 初始化文件级日志器
final _logger = FileLogger('xboard_outbound_mode.dart');

class XBoardOutboundMode extends StatelessWidget {
  const XBoardOutboundMode({super.key});
  void _handleModeChange(WidgetRef ref, Mode modeOption) {
    _logger.debug('[XBoardOutboundMode] 切换模式到: $modeOption');
    globalState.appController.changeMode(modeOption);
    if (modeOption == Mode.global) {
      _logger.debug('[XBoardOutboundMode] 切换到全局模式，执行自动节点选择');
      Future.delayed(const Duration(milliseconds: 100), () {
        _selectValidProxyForGlobalMode(ref);
      });
    }
  }

  Future<void> _handleTunToggle(
    BuildContext context,
    WidgetRef ref,
    bool selected,
  ) async {
    if (selected) {
      final storageService = ref.read(storageServiceProvider);
      final hasShownResult = await storageService.hasTunFirstUseShown();
      final hasShown = hasShownResult.dataOrNull ?? false;
      if (!hasShown) {
        if (context.mounted) {
          final shouldEnable = await TunIntroductionDialog.show(context);
          if (shouldEnable == true) {
            await storageService.markTunFirstUseShown();
            ref
                .read(patchClashConfigProvider.notifier)
                .updateState((state) => state.copyWith.tun(enable: true));
          }
        }
      } else {
        ref
            .read(patchClashConfigProvider.notifier)
            .updateState((state) => state.copyWith.tun(enable: true));
      }
    } else {
      ref
          .read(patchClashConfigProvider.notifier)
          .updateState((state) => state.copyWith.tun(enable: false));
    }
  }

  void _selectValidProxyForGlobalMode(WidgetRef ref) {
    _logger.debug('[XBoardOutboundMode] 开始选择有效代理节点');
    final groups = ref.read(groupsProvider);
    if (groups.isEmpty) {
      _logger.debug('[XBoardOutboundMode] 没有可用的代理组');
      return;
    }
    final globalGroup = groups.firstWhere(
      (group) => group.name == GroupName.GLOBAL.name,
      orElse: () => groups.first,
    );
    _logger.debug(
      '[XBoardOutboundMode] 找到全局组: ${globalGroup.name}, 节点数: ${globalGroup.all.length}',
    );
    if (globalGroup.all.isEmpty) {
      _logger.debug('[XBoardOutboundMode] 全局组没有可用节点');
      return;
    }
    Proxy? validProxy;
    for (final proxy in globalGroup.all) {
      _logger.debug('[XBoardOutboundMode] 检查节点: ${proxy.name}');
      if (proxy.name.toUpperCase() != 'DIRECT' &&
          proxy.name.toLowerCase() != 'direct' &&
          proxy.name.toUpperCase() != 'REJECT') {
        validProxy = proxy;
        _logger.debug('[XBoardOutboundMode] 选择有效代理节点: ${proxy.name}');
        break;
      }
    }
    if (validProxy != null) {
      _logger.debug('[XBoardOutboundMode] 设置选中代理: ${validProxy.name}');
      globalState.appController.updateCurrentSelectedMap(
        globalGroup.name,
        validProxy.name,
      );
      _logger.debug('[XBoardOutboundMode] 代理节点设置完成');
    } else {
      _logger.debug('[XBoardOutboundMode] 没有找到有效的代理节点');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer(
      builder: (context, ref, child) {
        final showGlobalMode = ref.watch(
          appSettingProvider.select((state) => state.developerMode),
        );
        final mode = ref.watch(
          patchClashConfigProvider.select((state) => state.mode),
        );
        final tunEnabled = ref.watch(
          patchClashConfigProvider.select((state) => state.tun.enable),
        );
        final theme = Theme.of(context);
        final background = theme.colorScheme.surfaceContainerHigh;

        Widget segment({
          required String label,
          required IconData icon,
          required bool selected,
          required VoidCallback onTap,
          bool first = false,
          bool last = false,
          bool exclusive = true,
        }) {
          return Expanded(
            child: ConnectedButton(
              first: first,
              last: last,
              selected: selected,
              mutuallyExclusive: exclusive,
              outer: 26,
              inner: 8,
              background: background,
              onTap: onTap,
              semanticLabel: label,
              builder: (foreground) => Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 10,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 28),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(icon, size: 16, color: foreground),
                      const SizedBox(width: 5),
                      Flexible(
                        child: Text(
                          label,
                          style: theme.textTheme.labelLarge?.copyWith(
                            color: foreground,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        }

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ConnectedButtonGroup(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                segment(
                  first: true,
                  label: Intl.message(Mode.rule.name),
                  icon: Icons.rule_rounded,
                  selected: mode == Mode.rule,
                  onTap: () {
                    if (mode != Mode.rule) _handleModeChange(ref, Mode.rule);
                  },
                ),
                if (showGlobalMode)
                  segment(
                    label: Intl.message(Mode.global.name),
                    icon: Icons.public_rounded,
                    selected: mode == Mode.global,
                    onTap: () {
                      if (mode != Mode.global) {
                        _handleModeChange(ref, Mode.global);
                      }
                    },
                  ),
                segment(
                  last: true,
                  label: 'TUN',
                  icon: Icons.hub_outlined,
                  selected: tunEnabled,
                  exclusive: false,
                  onTap: () => _handleTunToggle(context, ref, !tunEnabled),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              _getModeDescription(mode, tunEnabled, context),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        );
      },
    );
  }

  String _getModeDescription(Mode mode, bool tunEnabled, BuildContext context) {
    final tunStatus = tunEnabled
        ? ' | ${AppLocalizations.of(context).xboardTunEnabled}'
        : '';
    switch (mode) {
      case Mode.rule:
        return '${AppLocalizations.of(context).xboardProxyModeRuleDescription}$tunStatus';
      case Mode.global:
        return '${AppLocalizations.of(context).xboardProxyModeGlobalDescription}$tunStatus';
      case Mode.direct:
        return '${AppLocalizations.of(context).xboardProxyModeDirectDescription}$tunStatus';
    }
  }
}
