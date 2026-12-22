import 'package:fl_clash/common/constant.dart';
import 'package:flutter/material.dart';
import 'package:prism_ui/measure.dart';
import 'package:prism_ui/theme_data.dart' as prism;
import 'package:prism_ui/view_scope.dart';

ColorScheme lemonColorScheme(
  ColorScheme base, {
  required bool useDefaultAccent,
}) {
  final dark = base.brightness == Brightness.dark;
  final neutral = base.copyWith(
    surface: dark ? const Color(0xFF161616) : const Color(0xFFF6F6F6),
    surfaceBright: dark ? const Color(0xFF343434) : Colors.white,
    surfaceContainerLowest: dark ? const Color(0xFF111111) : Colors.white,
    surfaceContainerLow: dark ? const Color(0xFF202020) : Colors.white,
    surfaceContainer: dark ? const Color(0xFF252525) : const Color(0xFFF4F4F4),
    surfaceContainerHigh: dark
        ? const Color(0xFF313131)
        : const Color(0xFFEEEEEE),
    surfaceContainerHighest: dark
        ? const Color(0xFF3D3D3D)
        : const Color(0xFFE3E3E3),
    onSurface: dark ? const Color(0xFFF0F0F0) : const Color(0xFF181818),
    onSurfaceVariant: dark ? const Color(0xFFBFBFBF) : const Color(0xFF555555),
    outline: dark ? const Color(0xFF969696) : const Color(0xFF686868),
    outlineVariant: dark ? const Color(0xFF4C4C4C) : const Color(0xFFCCCCCC),
  );
  if (!useDefaultAccent) return neutral;

  final accent = ColorScheme.fromSeed(
    seedColor: const Color(0xFF222222),
    brightness: base.brightness,
    dynamicSchemeVariant: DynamicSchemeVariant.monochrome,
  );
  return neutral.copyWith(
    primary: accent.primary,
    onPrimary: accent.onPrimary,
    primaryContainer: accent.primaryContainer,
    onPrimaryContainer: accent.onPrimaryContainer,
    secondary: accent.secondary,
    onSecondary: accent.onSecondary,
    secondaryContainer: accent.secondaryContainer,
    onSecondaryContainer: accent.onSecondaryContainer,
    tertiary: accent.tertiary,
    onTertiary: accent.onTertiary,
    inversePrimary: accent.inversePrimary,
    surfaceTint: Colors.transparent,
    inverseSurface: accent.inverseSurface,
    onInverseSurface: accent.onInverseSurface,
  );
}

ThemeData lemonMaterialTheme(
  ColorScheme colors,
  PageTransitionsTheme transitions,
) {
  final dark = colors.brightness == Brightness.dark;
  return ThemeData(
    useMaterial3: true,
    colorScheme: colors,
    pageTransitionsTheme: transitions,
    scaffoldBackgroundColor: dark ? colors.surface : colors.surfaceContainer,
    cardTheme: CardThemeData(
      elevation: 0,
      color: dark ? colors.surfaceContainer : colors.surfaceBright,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: colors.outlineVariant),
      ),
    ),
  );
}

class LemonPrismScope extends StatelessWidget {
  const LemonPrismScope({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final platform = theme.platform;
    final scheme =
        prism.ColorScheme.fromSeed(
          seedColor: colors.primary,
          brightness: colors.brightness,
        ).copyWith(
          primary: colors.primary,
          onPrimary: colors.onPrimary,
          primaryContainer: colors.primaryContainer,
          onPrimaryContainer: colors.onPrimaryContainer,
          secondary: colors.secondary,
          secondaryContainer: colors.secondaryContainer,
          onSecondaryContainer: colors.onSecondaryContainer,
          tertiary: colors.tertiary,
          error: colors.error,
          onError: colors.onError,
          errorContainer: colors.errorContainer,
          onErrorContainer: colors.onErrorContainer,
          surface: colors.surface,
          surfaceBright: colors.surfaceBright,
          surfaceContainerLowest: colors.surfaceContainerLowest,
          surfaceContainerLow: colors.surfaceContainerLow,
          surfaceContainer: colors.surfaceContainer,
          surfaceContainerHigh: colors.surfaceContainerHigh,
          surfaceContainerHighest: colors.surfaceContainerHighest,
          onSurface: colors.onSurface,
          onSurfaceVariant: colors.onSurfaceVariant,
          outline: colors.outline,
          outlineVariant: colors.outlineVariant,
          shadow: colors.shadow,
          scrim: colors.scrim,
        );
    return prism.Theme(
      data: prism.ThemeData(colorScheme: scheme),
      child: ViewScope(
        size: MediaQuery.sizeOf(context),
        isMobile: !isLemonDesktop(platform),
        child: MeasureScope(
          measure: Measure.of(
            context,
            MediaQuery.textScalerOf(context).scale(1),
          ),
          child: child,
        ),
      ),
    );
  }
}

bool isLemonDesktop(TargetPlatform platform) => switch (platform) {
  TargetPlatform.macOS ||
  TargetPlatform.windows ||
  TargetPlatform.linux => true,
  _ => false,
};

bool usesDefaultLemonAccent(int? value) =>
    value == null || value == defaultPrimaryColor;
