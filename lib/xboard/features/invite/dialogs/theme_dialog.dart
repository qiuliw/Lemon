import 'package:prism_ui/theme_data.dart' as prism;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/providers/providers.dart';

class ThemeDialog extends ConsumerWidget {
  const ThemeDialog({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final currentThemeMode = ref.read(
      themeSettingProvider.select((state) => state.themeMode),
    );

    return AlertDialog(
      title: Text(currentAppLocalizations.selectTheme),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          RadioListTile<ThemeMode>(
            title: Row(
              children: [
                const Icon(Icons.auto_mode),
                const SizedBox(width: 8),
                Text(currentAppLocalizations.auto),
              ],
            ),
            value: ThemeMode.system,
            groupValue: ThemeMode.values.byName(currentThemeMode.name),
            onChanged: (value) {
              if (value != null) {
                ref
                    .read(themeSettingProvider.notifier)
                    .update(
                      (state) => state.copyWith(
                        themeMode: prism.ThemeMode.values.byName(value.name),
                      ),
                    );
                Navigator.of(context).pop();
              }
            },
          ),
          RadioListTile<ThemeMode>(
            title: Row(
              children: [
                const Icon(Icons.light_mode),
                const SizedBox(width: 8),
                Text(currentAppLocalizations.light),
              ],
            ),
            value: ThemeMode.light,
            groupValue: ThemeMode.values.byName(currentThemeMode.name),
            onChanged: (value) {
              if (value != null) {
                ref
                    .read(themeSettingProvider.notifier)
                    .update(
                      (state) => state.copyWith(
                        themeMode: prism.ThemeMode.values.byName(value.name),
                      ),
                    );
                Navigator.of(context).pop();
              }
            },
          ),
          RadioListTile<ThemeMode>(
            title: Row(
              children: [
                const Icon(Icons.dark_mode),
                const SizedBox(width: 8),
                Text(currentAppLocalizations.dark),
              ],
            ),
            value: ThemeMode.dark,
            groupValue: ThemeMode.values.byName(currentThemeMode.name),
            onChanged: (value) {
              if (value != null) {
                ref
                    .read(themeSettingProvider.notifier)
                    .update(
                      (state) => state.copyWith(
                        themeMode: prism.ThemeMode.values.byName(value.name),
                      ),
                    );
                Navigator.of(context).pop();
              }
            },
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(currentAppLocalizations.cancel),
        ),
      ],
    );
  }
}
