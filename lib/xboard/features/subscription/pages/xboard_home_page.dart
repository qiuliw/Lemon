import 'dart:async';
import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/views/dashboard/widgets/live_status.dart';
import 'package:fl_clash/views/profiles/extend/extend.dart';
import 'package:fl_clash/xboard/ui/lemon_theme.dart';
import 'package:fl_clash/xboard/ui/ink_card.dart';
import 'package:fl_clash/xboard/ui/lemon_icon.dart';
import 'package:fl_clash/xboard/features/auth/providers/xboard_user_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:fl_clash/l10n/l10n.dart';

import 'package:fl_clash/xboard/features/shared/shared.dart';
import 'package:fl_clash/xboard/features/latency/services/auto_latency_service.dart';
import 'package:fl_clash/xboard/features/subscription/services/subscription_status_checker.dart';
import 'package:fl_clash/xboard/features/profile/providers/profile_import_provider.dart';
import '../widgets/clash_settings_card.dart';
import '../widgets/home_layout.dart';
import '../widgets/home_summary_card.dart';
import '../widgets/subscription_usage_card.dart';
import '../widgets/supported_apps_card.dart';
import '../widgets/xboard_connect_button.dart';

class XBoardHomePage extends ConsumerStatefulWidget {
  const XBoardHomePage({super.key});
  @override
  ConsumerState<XBoardHomePage> createState() => _XBoardHomePageState();
}

class _XBoardHomePageState extends ConsumerState<XBoardHomePage>
    with AutomaticKeepAliveClientMixin {
  bool _hasInitialized = false;
  bool _hasStartedLatencyTesting = false;
  bool _hasCheckedSubscriptionStatus = false;

  @override
  bool get wantKeepAlive => true; // 保持页面状态，防止重建

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_hasInitialized) return;
      _hasInitialized = true;
      final userState = ref.read(xboardUserProvider);
      if (userState.isAuthenticated) {
        // 等待订阅导入完成后再检查订阅状态
        _waitForSubscriptionImportThenCheck();
      }
      autoLatencyService.initialize(ref);
      _waitForGroupsAndStartTesting();
    });
    ref.listenManual(xboardUserProvider, (previous, next) {
      if (next.errorMessage == 'TOKEN_EXPIRED') {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _showTokenExpiredDialog();
        });
      }
    });

    // 监听订阅导入完成事件
    ref.listenManual(profileImportProvider, (previous, next) {
      // 从导入中变为完成（成功或失败）
      if (previous?.isImporting == true &&
          !next.isImporting &&
          !_hasCheckedSubscriptionStatus) {
        _hasCheckedSubscriptionStatus = true;
        Future.delayed(const Duration(milliseconds: 500), () {
          if (mounted) {
            subscriptionStatusChecker.checkSubscriptionStatusOnStartup(
              context,
              ref,
            );
          }
        });
      }
    });

    ref.listenManual(currentProfileProvider, (previous, next) {
      if (previous?.label != next?.label && previous != null) {
        Future.delayed(const Duration(milliseconds: 1500), () {
          if (mounted) {
            autoLatencyService.testCurrentNode(forceTest: true);
          }
        });
      }
    });
    ref.listenManual(groupsProvider, (previous, next) {
      if ((previous?.isEmpty ?? true) &&
          next.isNotEmpty &&
          !_hasStartedLatencyTesting) {
        _hasStartedLatencyTesting = true;
        Future.delayed(const Duration(seconds: 2), () {
          if (mounted) {
            _performInitialLatencyTest();
          }
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final labels = AppLocalizations.of(context);
    final theme = Theme.of(context);
    final desktop = isLemonDesktop(theme.platform);
    final profile = ref.watch(currentProfileProvider);
    final hasServiceFaults = ref.watch(
      serviceFaultsProvider.select((faults) => faults.isNotEmpty),
    );

    return Scaffold(
      appBar: desktop
          ? null
          : AppBar(
              automaticallyImplyLeading: false,
              toolbarHeight: kToolbarHeight,
              backgroundColor: Colors.transparent,
              surfaceTintColor: Colors.transparent,
              elevation: 0,
              scrolledUnderElevation: 0,
              leadingWidth: 120,
              leading: TextButton.icon(
                icon: const Icon(Icons.support_agent, size: 20),
                label: Text(labels.onlineSupport),
                onPressed: () => context.push('/support'),
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 8,
                  ),
                  minimumSize: Size.zero,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
              actions: [
                if (hasServiceFaults) const LiveStatusButton(),
                TextButton.icon(
                  icon: const Icon(Icons.card_giftcard, size: 20),
                  label: Text(labels.xboardPlanInfo),
                  onPressed: () => context.push('/plans'),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    minimumSize: Size.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                ),
                const Padding(
                  padding: EdgeInsetsDirectional.only(end: 8),
                  child: NoticeBell(),
                ),
              ],
            ),
      body: SafeArea(
        top: false,
        bottom: desktop,
        child: SingleChildScrollView(
          padding: EdgeInsets.only(
            top: 10,
            bottom: 24 + (desktop ? 0 : MediaQuery.paddingOf(context).bottom),
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1080),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (desktop)
                    Row(
                      children: [
                        const Expanded(child: NoticeBanner()),
                        if (hasServiceFaults) const LiveStatusButton(),
                        const Padding(
                          padding: EdgeInsetsDirectional.only(
                            end: 16,
                            bottom: 4,
                          ),
                          child: NoticeBell(),
                        ),
                      ],
                    )
                  else
                    const NoticeBanner(),
                  Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: desktop ? 24 : 16,
                    ),
                    child: HomeLayout(
                      usage: _buildUsageSection(),
                      connection: _buildConnection(context, labels),
                      mode: const XBoardOutboundMode(),
                      tun: const XBoardTunToggle(),
                      overrideEntry: profile == null
                          ? null
                          : _buildRulesEntry(context, labels, profile.id),
                      apps: SupportedAppsCard(desktop: desktop),
                      clashSettings: const ClashSettingsCard(),
                      pairClashSettings: desktop,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildUsageSection() {
    return Consumer(
      builder: (context, ref, child) {
        final currentProfile = ref.watch(currentProfileProvider);
        return SubscriptionUsageCard(
          subscriptionInfo: ref.subscriptionInfo,
          userInfo: ref.userInfo,
          profileSubscriptionInfo: currentProfile?.subscriptionInfo,
        );
      },
    );
  }

  Widget _buildConnection(BuildContext context, AppLocalizations labels) {
    final connected = ref.watch(
      runTimeProvider.select((value) => value != null),
    );
    final theme = Theme.of(context);
    final statusColor = connected
        ? Colors.green
        : theme.colorScheme.onSurfaceVariant;
    return HomeSummaryCard(
      title: labels.lemonProxyConnection,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          Icon(Icons.circle, size: 6, color: statusColor),
          Flexible(
            child: Text(
              connected
                  ? labels.lemonProxyConnected
                  : labels.lemonProxyDisconnected,
              textAlign: TextAlign.end,
              style: theme.textTheme.bodySmall?.copyWith(color: statusColor),
            ),
          ),
        ],
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 15,
        children: [NodeSelectorBar(embedded: true), XBoardConnectButton()],
      ),
    );
  }

  Widget _buildRulesEntry(
    BuildContext context,
    AppLocalizations labels,
    int profileId,
  ) {
    return InkCard(
      padding: EdgeInsets.zero,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute<void>(
            builder: (_) => Scaffold(body: ExtendView(profileId: profileId)),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: InkCard.controlMinHeight,
            ),
            child: Row(
              children: [
                const Icon(Icons.list_alt_rounded, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    labels.lemonSubscriptionRules,
                    style: Theme.of(context).textTheme.bodyLarge,
                  ),
                ),
                const SizedBox(width: 6),
                const LemonIcon(LemonGlyph.next, size: 18),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 等待订阅导入完成后再检查订阅状态（备用方案）
  /// 如果3秒后还没有触发导入完成监听器，则主动检查
  void _waitForSubscriptionImportThenCheck() async {
    await Future.delayed(const Duration(seconds: 3));

    // 如果已经通过监听器检查过了，就不再检查
    if (_hasCheckedSubscriptionStatus) {
      return;
    }

    _hasCheckedSubscriptionStatus = true;
    if (mounted) {
      subscriptionStatusChecker.checkSubscriptionStatusOnStartup(context, ref);
    }
  }

  void _showTokenExpiredDialog() {
    if (!mounted) return;
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        title: Text(currentAppLocalizations.xboardTokenExpiredTitle),
        content: Text(currentAppLocalizations.xboardTokenExpiredContent),
        actions: [
          TextButton(
            onPressed: () async {
              final userNotifier = ref.read(xboardUserProvider.notifier);
              // 先关闭对话框
              if (context.mounted) {
                Navigator.of(context).pop();
              }
              // 清除错误状态
              userNotifier.clearTokenExpiredError();
              // 处理 Token 过期（清除数据）
              await userNotifier.handleTokenExpired();
              // 使用 go_router 导航到登录页（会清除所有路由）
              if (context.mounted) {
                context.go('/login');
              }
            },
            child: Text(currentAppLocalizations.xboardRelogin),
          ),
        ],
      ),
    );
  }

  void _waitForGroupsAndStartTesting() {
    if (_hasStartedLatencyTesting) {
      return;
    }
    Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }
      try {
        final groups = ref.read(groupsProvider);
        if (groups.isNotEmpty && !_hasStartedLatencyTesting) {
          timer.cancel();
          _hasStartedLatencyTesting = true;
          Future.delayed(const Duration(seconds: 2), () {
            if (mounted) {
              _performInitialLatencyTest();
            }
          });
        }
      } catch (e) {
        debugPrint("[XBoardHomePage] Initial latency check failed: $e");
      }
    });
  }

  void _performInitialLatencyTest() {
    if (!mounted) return;
    autoLatencyService.testCurrentNode();
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted) {
        final userState = ref.read(xboardUserProvider);
        if (userState.isAuthenticated) {
          autoLatencyService.testCurrentGroupNodes();
        }
      }
    });
  }
}
