import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/xboard/ui/ink_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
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
    ref.read(setupActionProvider.notifier).changeMode(modeOption);
    if (modeOption == Mode.global) {
      _logger.debug('[XBoardOutboundMode] 切换到全局模式，执行自动节点选择');
      Future.delayed(const Duration(milliseconds: 100), () {
        _selectValidProxyForGlobalMode(ref);
      });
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
      ref
          .read(profilesActionProvider.notifier)
          .updateCurrentSelectedMap(globalGroup.name, validProxy.name);
      _logger.debug('[XBoardOutboundMode] 代理节点设置完成');
    } else {
      _logger.debug('[XBoardOutboundMode] 没有找到有效的代理节点');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer(
      builder: (context, ref, child) {
        final mode = ref.watch(
          patchClashConfigProvider.select((state) => state.mode),
        );
        final developerMode = ref.watch(
          appSettingProvider.select((state) => state.developerMode),
        );
        final labels = AppLocalizations.of(context);
        final theme = Theme.of(context);
        final colors = theme.colorScheme;
        final options = {
          Mode.rule: labels.rule,
          if (developerMode) Mode.global: labels.global,
          Mode.direct: labels.direct,
        };
        return InkCard(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          child: Semantics(
            explicitChildNodes: true,
            child: Row(
              spacing: 4,
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsetsDirectional.only(start: 6),
                    child: Text(
                      labels.xboardProxyMode,
                      style: theme.textTheme.bodyLarge,
                    ),
                  ),
                ),
                for (final option in options.entries)
                  Expanded(
                    child: Semantics(
                      selected: mode == option.key,
                      child: TextButton(
                        onPressed: () {
                          if (mode != option.key) {
                            _handleModeChange(ref, option.key);
                          }
                        },
                        style: TextButton.styleFrom(
                          minimumSize: const Size(0, 48),
                          foregroundColor: colors.onSurface,
                          backgroundColor: mode == option.key
                              ? colors.surfaceContainer
                              : Colors.transparent,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(7),
                          ),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 3,
                            vertical: 7,
                          ),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          mainAxisSize: MainAxisSize.min,
                          spacing: 5,
                          children: [
                            Icon(
                              mode == option.key
                                  ? Icons.radio_button_checked
                                  : Icons.radio_button_off,
                              size: 15,
                            ),
                            Flexible(
                              child: Text(
                                option.value,
                                style: theme.textTheme.bodyLarge,
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class XBoardTunToggle extends ConsumerWidget {
  const XBoardTunToggle({super.key});

  Future<void> _handleTunToggle(
    BuildContext context,
    WidgetRef ref,
    bool selected,
  ) async {
    if (selected) {
      final storageService = ref.read(storageServiceProvider);
      final hasShownResult = await storageService.hasTunFirstUseShown();
      final hasShown = hasShownResult.dataOrNull ?? false;
      if (!context.mounted) return;
      if (!hasShown) {
        if (context.mounted) {
          final shouldEnable = await TunIntroductionDialog.show(context);
          if (shouldEnable == true) {
            await storageService.markTunFirstUseShown();
            if (!context.mounted) return;
            ref
                .read(patchClashConfigProvider.notifier)
                .update((state) => state.copyWith.tun(enable: true));
          }
        }
      } else {
        ref
            .read(patchClashConfigProvider.notifier)
            .update((state) => state.copyWith.tun(enable: true));
      }
    } else {
      ref
          .read(patchClashConfigProvider.notifier)
          .update((state) => state.copyWith.tun(enable: false));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final enabled = ref.watch(
      patchClashConfigProvider.select((state) => state.tun.enable),
    );
    return InkCard(
      padding: EdgeInsets.zero,
      child: Center(
        child: SwitchListTile(
          minTileHeight: InkCard.controlMinHeight,
          contentPadding: const EdgeInsetsDirectional.fromSTEB(16, 0, 12, 0),
          title: Text(
            AppLocalizations.of(context).tun,
            style: Theme.of(context).textTheme.bodyLarge,
          ),
          value: enabled,
          onChanged: (value) => _handleTunToggle(context, ref, value),
        ),
      ),
    );
  }
}
