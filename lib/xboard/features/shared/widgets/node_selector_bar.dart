import 'package:fl_clash/xboard/ui/mili_scaffold.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/views/proxies/proxies.dart';
import 'package:fl_clash/widgets/widgets.dart' hide Theme;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_clash/xboard/features/latency/services/auto_latency_service.dart';
import 'package:fl_clash/xboard/features/latency/widgets/latency_indicator.dart';
import 'package:fl_clash/l10n/l10n.dart';
import 'package:fl_clash/xboard/ui/lemon_icon.dart';
import 'package:prism_ui/card.dart' as prism;
import 'package:prism_ui/list_row.dart' as prism;

class NodeSelectorBar extends ConsumerStatefulWidget {
  const NodeSelectorBar({super.key, this.embedded = false});

  final bool embedded;
  @override
  ConsumerState<NodeSelectorBar> createState() => _NodeSelectorBarState();
}

class _NodeSelectorBarState extends ConsumerState<NodeSelectorBar> {
  String? _lastProxyName;
  bool _isFirstBuild = true;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      autoLatencyService.initialize(ref);
      Future.delayed(const Duration(milliseconds: 1500), () {
        if (mounted) {
          autoLatencyService.testCurrentNode();
        }
      });
    });
  }

  @override
  Widget build(BuildContext context) {
    final groups = ref.watch(groupsProvider);
    final selectedMap = ref.watch(selectedMapProvider);
    final mode = ref.watch(
      patchClashConfigProvider.select((state) => state.mode),
    );
    ref.listen(runTimeProvider, (previous, next) {
      final wasConnected = previous != null;
      final isConnected = next != null;
      if (wasConnected != isConnected) {
        autoLatencyService.onConnectionStatusChanged(isConnected);
      }
    });
    ref.listen(selectedMapProvider, (previous, next) {
      if (previous != null && next != previous) {
        Future.delayed(const Duration(milliseconds: 300), () {
          if (mounted) {
            autoLatencyService.onNodeChanged();
          }
        });
      }
    });
    if (mode == Mode.direct && widget.embedded) {
      return _buildNodeCard(
        context,
        icon: Icons.route_outlined,
        title: AppLocalizations.of(context).direct,
      );
    }
    if (groups.isEmpty) {
      return _buildEmptyState(context);
    }
    Group? currentGroup;
    Proxy? currentProxy;
    if (mode == Mode.global) {
      currentGroup = groups.firstWhere(
        (group) => group.name == GroupName.GLOBAL.name,
        orElse: () => groups.first,
      );
    } else if (mode == Mode.rule) {
      for (final group in groups) {
        if (group.hidden == true) continue;
        if (group.name == GroupName.GLOBAL.name) continue;
        final selectedProxyName = selectedMap[group.name];
        if (selectedProxyName != null && selectedProxyName.isNotEmpty) {
          final referencedGroup = groups.firstWhere(
            (g) => g.name == selectedProxyName,
            orElse: () => group, // 如果没找到引用的组，就使用当前组
          );
          if (referencedGroup.name == selectedProxyName &&
              referencedGroup.type == GroupType.URLTest) {
            currentGroup = referencedGroup;
            break;
          } else {
            currentGroup = group;
            break;
          }
        }
      }
      if (currentGroup == null) {
        currentGroup = groups.firstWhere(
          (group) =>
              group.hidden != true && group.name != GroupName.GLOBAL.name,
          orElse: () => groups.first,
        );
        if (currentGroup.now != null && currentGroup.now!.isNotEmpty) {
          final nowValue = currentGroup.now!;
          final referencedGroup = groups.firstWhere(
            (g) => g.name == nowValue,
            orElse: () => currentGroup!,
          );
          if (referencedGroup.name == nowValue &&
              referencedGroup.type == GroupType.URLTest) {
            currentGroup = referencedGroup;
          }
        }
      }
    }
    if (currentGroup == null || currentGroup.all.isEmpty) {
      return _buildEmptyState(context);
    }
    final selectedProxyName = selectedMap[currentGroup.name] ?? "";
    String realNodeName;
    if (currentGroup.type == GroupType.URLTest) {
      realNodeName = currentGroup.now ?? "";
    } else {
      realNodeName = currentGroup.getCurrentSelectedName(selectedProxyName);
    }
    if (realNodeName.isNotEmpty) {
      currentProxy = currentGroup.all.firstWhere(
        (proxy) => proxy.name == realNodeName,
        orElse: () => currentGroup!.all.first,
      );
    } else {
      currentProxy = currentGroup.all.first;
    }
    _checkNodeChange(currentProxy);
    return _buildNodeCard(
      context,
      icon: Icons.router_outlined,
      title: currentProxy.name,
      subtitle: widget.embedded && currentGroup.name != GroupName.GLOBAL.name
          ? Text(
              currentGroup.name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            )
          : null,
      latency: _buildProxyLatency(currentProxy),
    );
  }

  Widget _buildNodeCard(
    BuildContext context, {
    required IconData icon,
    required String title,
    Widget? subtitle,
    Widget? latency,
  }) {
    void openProxies() => Navigator.of(context).push(
      MaterialPageRoute(
        builder: (context) => MiliScaffold(
          title: AppLocalizations.of(context).xboardProxy,
          body: const ProxiesView(),
        ),
      ),
    );
    final colors = Theme.of(context).colorScheme;
    if (widget.embedded) {
      return InkWell(
        onTap: openProxies,
        borderRadius: BorderRadius.circular(7),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            spacing: 8,
            children: [
              Icon(icon, size: 22, color: colors.onSurfaceVariant),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    if (subtitle != null)
                      DefaultTextStyle.merge(
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                        child: subtitle,
                      ),
                  ],
                ),
              ),
              if (latency != null) latency,
              const LemonIcon(LemonGlyph.next, size: 16),
            ],
          ),
        ),
      );
    }

    return prism.Card(
      radius: 18,
      onPressed: openProxies,
      child: prism.ListRow(
        leading: Icon(icon),
        title: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: subtitle ?? latency,
        trailing: const LemonIcon(LemonGlyph.next, size: 20),
        horizontalTitleGap: 10,
        minHeight: 66,
      ),
    );
  }

  Widget _buildProxyLatency(Proxy proxy) {
    final delayState = ref.watch(
      delayProvider(
        proxyName: proxy.name,
        testUrl: ref.read(patchClashConfigProvider).testUrl,
      ),
    );
    return LatencyIndicator(
      delayValue: delayState,
      onTap: () => _handleManualTest(proxy),
      showIcon: !widget.embedded,
      inline: widget.embedded,
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    final labels = AppLocalizations.of(context);
    return _buildNodeCard(
      context,
      icon: Icons.wifi_off_rounded,
      title: labels.xboardNoAvailableNodes,
      subtitle: Text(labels.xboardClickToSetupNodes),
    );
  }

  void _checkNodeChange(Proxy currentProxy) {
    if (_isFirstBuild) {
      _lastProxyName = currentProxy.name;
      _isFirstBuild = false;
      return;
    }
    if (_lastProxyName != currentProxy.name) {
      _lastProxyName = currentProxy.name;
      autoLatencyService.onNodeChanged();
    }
  }

  void _handleManualTest(Proxy proxy) {
    autoLatencyService.testProxy(proxy, forceTest: true);
  }
}
