import 'dart:io';
import 'dart:math' as math;

import 'package:fl_clash/l10n/l10n.dart';
import 'package:fl_clash/models/models.dart' as fl_models;
import 'package:fl_clash/xboard/domain/domain.dart';
import 'package:fl_clash/xboard/features/auth/providers/xboard_user_provider.dart';
import 'package:fl_clash/xboard/features/subscription/providers/xboard_subscription_provider.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:prism_ui/card.dart' as prism;
import 'package:prism_ui/common_button.dart' as prism;

import '../services/subscription_status_service.dart';

class SubscriptionUsageCard extends ConsumerWidget {
  const SubscriptionUsageCard({
    super.key,
    this.subscriptionInfo,
    this.userInfo,
    this.profileSubscriptionInfo,
  });

  final DomainSubscription? subscriptionInfo;
  final DomainUser? userInfo;
  final fl_models.SubscriptionInfo? profileSubscriptionInfo;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userState = ref.watch(xboardUserProvider);
    final labels = AppLocalizations.of(context);
    final usage = _usage;
    final status = subscriptionStatusService.checkSubscriptionStatus(
      userState: userState,
      profileSubscriptionInfo: usage,
    );

    return prism.Card(
      radius: 24,
      padding: const EdgeInsets.all(20),
      inert: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            labels.lemonCurrentPlan,
            style: Theme.of(
              context,
            ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 14),
          if (status.type == SubscriptionStatusType.valid ||
              (status.type == SubscriptionStatusType.notLoggedIn &&
                  usage != null))
            _buildUsage(context, labels, usage!)
          else
            _buildStatus(context, ref, labels, status, userState.isLoading),
        ],
      ),
    );
  }

  fl_models.SubscriptionInfo? get _usage {
    final profile = profileSubscriptionInfo;
    final subscription = subscriptionInfo;
    final user = userInfo;
    final validPlan = (subscription?.planId ?? user?.planId ?? 0) > 0;
    if (profile == null && !validPlan) return null;

    final cap = subscription?.transferLimit ?? user?.transferLimit ?? 0;
    final hasProfileTraffic = profile != null && profile.total > 0;
    final expires = subscription?.expiredAt ?? user?.expiredAt;
    return fl_models.SubscriptionInfo(
      upload: hasProfileTraffic
          ? profile.upload
          : subscription?.uploadedBytes ??
                user?.uploadedBytes ??
                profile?.upload ??
                0,
      download: hasProfileTraffic
          ? profile.download
          : subscription?.downloadedBytes ??
                user?.downloadedBytes ??
                profile?.download ??
                0,
      total: hasProfileTraffic ? profile.total : cap,
      expire: profile != null && profile.expire > 0
          ? profile.expire
          : (expires?.millisecondsSinceEpoch ?? 0) ~/ 1000,
    );
  }

  Widget _buildUsage(
    BuildContext context,
    AppLocalizations labels,
    fl_models.SubscriptionInfo usage,
  ) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final used = math.max(0, usage.upload + usage.download);
    final total = math.max(0, usage.total);
    final progress = total == 0 ? 0.0 : (used / total).clamp(0.0, 1.0);
    final expires = usage.expire > 0
        ? DateTime.fromMillisecondsSinceEpoch(usage.expire * 1000)
        : null;
    final days = expires == null
        ? null
        : math.max(0, expires.difference(DateTime.now()).inDays);
    final caption = theme.textTheme.bodySmall?.copyWith(
      color: colors.onSurfaceVariant,
    );
    final detail = '${labels.xboardUsedTraffic} ${_formatBytes(context, used)}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final data = _metric(
              theme,
              label: labels.lemonRemainingData,
              value: total > 0
                  ? _formatBytes(context, math.max(0, total - used))
                  : '—',
            );
            final time = _metric(
              theme,
              label: labels.lemonRemainingValidity,
              value: days == null ? '—' : '$days ${labels.xboardDays}',
            );
            if (constraints.maxWidth < 235 ||
                MediaQuery.textScalerOf(context).scale(26) > 36) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [data, const SizedBox(height: 12), time],
              );
            }
            return Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(flex: 3, child: data),
                const SizedBox(width: 12),
                Expanded(flex: 2, child: time),
              ],
            );
          },
        ),
        const SizedBox(height: 18),
        if (total > 0) ...[
          _UsageMeter(progress: progress, label: detail),
          const SizedBox(height: 8),
        ],
        Text(
          total > 0 ? '$detail / ${_formatBytes(context, total)}' : detail,
          style: caption,
        ),
      ],
    );
  }

  Widget _metric(
    ThemeData theme, {
    required String label,
    required String value,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          value,
          style: theme.textTheme.headlineSmall?.copyWith(
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }

  Widget _buildStatus(
    BuildContext context,
    WidgetRef ref,
    AppLocalizations labels,
    SubscriptionStatusResult status,
    bool loading,
  ) {
    final theme = Theme.of(context);
    final (title, detail, action, icon) = switch (status.type) {
      SubscriptionStatusType.expired => (
        labels.xboardSubscriptionExpired,
        status.getDetailMessage(context) ?? labels.xboardRenewToContinue,
        labels.xboardRenewPlan,
        Icons.schedule_rounded,
      ),
      SubscriptionStatusType.exhausted => (
        labels.xboardTrafficExhausted,
        status.getDetailMessage(context) ??
            labels.xboardBuyMoreTrafficOrUpgrade,
        labels.xboardPurchaseTraffic,
        Icons.data_usage_rounded,
      ),
      SubscriptionStatusType.noSubscription => (
        labels.xboardNoAvailableSubscription,
        labels.xboardPurchaseSubscriptionToUse,
        labels.xboardPurchasePlan,
        Icons.credit_card_rounded,
      ),
      _ => (
        labels.xboardNoSubscriptionInfo,
        labels.xboardLoginToViewSubscription,
        null,
        Icons.cloud_off_outlined,
      ),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(icon, color: theme.colorScheme.primary),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                title,
                style: theme.textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            if (action != null)
              IconButton(
                tooltip: labels.refresh,
                onPressed: loading
                    ? null
                    : () {
                        ref
                            .read(xboardUserProvider.notifier)
                            .refreshSubscriptionInfo();
                      },
                icon: loading
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.refresh_rounded),
              ),
          ],
        ),
        Text(
          detail,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        if (status.expiredAt case final expires?)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              '${labels.xboardExpiryTime} ${DateFormat.yMMMd().add_jm().format(expires)}',
              style: theme.textTheme.bodySmall,
            ),
          ),
        if (action != null) ...[
          const SizedBox(height: 14),
          prism.FilledButton(
            onPressed: () => _handleRenewAction(context, ref),
            child: Text(action),
          ),
        ],
      ],
    );
  }

  String _formatBytes(BuildContext context, int bytes) {
    const units = ['B', 'KB', 'MB', 'GB', 'TB'];
    var unit = 0;
    var value = bytes.toDouble();
    while (value >= 1024 && unit < units.length - 1) {
      value /= 1024;
      unit++;
    }
    final format = NumberFormat.decimalPattern(
      Localizations.localeOf(context).toString(),
    )..maximumFractionDigits = unit == 0 || value >= 100 ? 0 : 1;
    return '${format.format(value)} ${units[unit]}';
  }

  Future<void> _handleRenewAction(BuildContext context, WidgetRef ref) async {
    final isDesktop =
        Platform.isLinux || Platform.isWindows || Platform.isMacOS;

    // 尝试获取用户当前订阅的套餐ID
    final userState = ref.read(xboardUserProvider);
    final currentPlanId = userState.subscriptionInfo?.planId;

    if (currentPlanId != null) {
      // 确保套餐列表已加载
      var plans = ref.read(xboardSubscriptionProvider);
      if (plans.isEmpty) {
        await ref.read(xboardSubscriptionProvider.notifier).loadPlans();
        if (!context.mounted) return;
        plans = ref.read(xboardSubscriptionProvider);
      }

      final currentPlan = plans
          .where((plan) => plan.id == currentPlanId)
          .firstOrNull;

      if (currentPlan != null) {
        if (isDesktop) {
          // 桌面端：通过URL参数传递套餐ID，Plans页面内部会显示购买界面
          context.go('/plans?planId=$currentPlanId');
        } else {
          // 移动端：直接跳转到全屏购买页面
          context.push('/plans/purchase', extra: currentPlan);
        }
        return;
      }
    }

    // 没找到套餐：跳转到套餐列表页面
    if (isDesktop) {
      context.go('/plans');
    } else {
      context.push('/plans');
    }
  }
}

class _UsageMeter extends StatelessWidget {
  const _UsageMeter({required this.progress, required this.label});

  static const _segmentCount = 24;

  final double progress;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      label: label,
      value: NumberFormat.percentPattern().format(progress),
      child: Row(
        spacing: 2,
        children: [
          for (var index = 0; index < _segmentCount; index++)
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(2),
                child: ColoredBox(
                  color: colors.surfaceContainerHighest,
                  child: SizedBox(
                    height: 8,
                    child: FractionallySizedBox(
                      alignment: AlignmentDirectional.centerStart,
                      widthFactor: (progress * _segmentCount - index)
                          .clamp(0, 1)
                          .toDouble(),
                      child: ColoredBox(color: colors.primary),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
