import 'package:fl_clash/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:fl_clash/xboard/ui/lemon_icon.dart';

import 'home_summary_card.dart';

enum _SupportedApp {
  google('Google', 'google'),
  github('GitHub', 'github'),
  youtube('YouTube', 'youtube'),
  chatgpt('ChatGPT', 'openai'),
  claude('Claude', 'claude'),
  gemini('Gemini', 'gemini'),
  netflix('Netflix', 'netflix'),
  disneyPlus('Disney+', 'disneyplus'),
  primeVideo('Prime Video', 'primevideo'),
  spotify('Spotify', 'spotify'),
  tiktok('TikTok', 'tiktok'),
  discord('Discord', 'discord'),
  bilibili('Bilibili', 'bilibili');

  const _SupportedApp(this.name, this.icon);

  final String name;
  final String icon;
}

class SupportedAppsCard extends StatelessWidget {
  const SupportedAppsCard({super.key, this.desktop = false});

  final bool desktop;

  void _showAll(BuildContext context) {
    final labels = AppLocalizations.of(context);
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(labels.lemonSupportedApps),
        content: SizedBox(
          width: 400,
          child: Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 14,
            children: [
              for (final app in _SupportedApp.values)
                SizedBox(width: 78, child: _AppBadge(app: app)),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: Text(labels.close),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final labels = AppLocalizations.of(context);
    return HomeSummaryCard(
      title: labels.lemonSupportedApps,
      trailing: const LemonIcon(LemonGlyph.next, size: 16),
      onTap: () => _showAll(context),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: desktop ? 160 : 0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var row = 0; row < 2; row++) ...[
              if (row > 0) SizedBox(height: desktop ? 18 : 12),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final app in _SupportedApp.values.skip(row * 4).take(4))
                    Expanded(child: _AppBadge(app: app)),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _AppBadge extends StatelessWidget {
  const _AppBadge({required this.app});

  final _SupportedApp app;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SvgPicture.asset(
          'assets/images/services/${app.icon}.svg',
          width: 22,
          height: 22,
          theme: SvgTheme(currentColor: colors.onSurface),
          colorFilter: ColorFilter.mode(colors.onSurface, BlendMode.srcIn),
          excludeFromSemantics: true,
        ),
        const SizedBox(height: 5),
        Text(
          app.name,
          textAlign: TextAlign.center,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.bodySmall?.copyWith(
            color: colors.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}
