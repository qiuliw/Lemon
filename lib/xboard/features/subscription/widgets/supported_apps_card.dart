import 'package:fl_clash/l10n/l10n.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:prism_ui/card.dart' as prism;
import 'package:prism_ui/shape.dart' as prism;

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
  const SupportedAppsCard({super.key});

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
    final theme = Theme.of(context);
    final labels = AppLocalizations.of(context);
    return prism.Card(
      radius: 20,
      padding: const EdgeInsets.all(16),
      onPressed: () => _showAll(context),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  labels.lemonSupportedApps,
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.onSurface,
                  ),
                ),
              ),
              Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final app in _SupportedApp.values.take(4))
                Expanded(child: _AppBadge(app: app)),
            ],
          ),
        ],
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
        SizedBox.square(
          dimension: 38,
          child: DecoratedBox(
            decoration: ShapeDecoration(
              color: colors.surfaceContainer,
              shape: prism.AppShape.md,
            ),
            child: Center(
              child: SvgPicture.asset(
                'assets/images/services/${app.icon}.svg',
                width: 22,
                height: 22,
                theme: SvgTheme(currentColor: colors.onSurface),
                excludeFromSemantics: true,
              ),
            ),
          ),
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
