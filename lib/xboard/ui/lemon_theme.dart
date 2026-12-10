import 'package:fl_clash/common/constant.dart';
import 'package:flutter/material.dart';
import 'package:flutter_gradients/flutter_gradients.dart';
import 'package:prism_ui/measure.dart';
import 'package:prism_ui/surface.dart';
import 'package:prism_ui/theme_data.dart' as prism;
import 'package:prism_ui/view_scope.dart';

final _crystalline = FlutterGradients.crystalline(
  tileMode: TileMode.clamp,
) as LinearGradient;
final _crystallineMint = _crystalline.colors.first;
final _crystallineMist = _crystalline.colors.last;
const _mintSeed = Color(0xFF157D6B);

Widget crystallineButtonBackground(
  BuildContext context,
  Set<WidgetState> states,
  Widget? child,
) {
  if (states.contains(WidgetState.disabled)) {
    return child ?? const SizedBox.shrink();
  }
  return DecoratedBox(
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: _crystalline.begin,
        end: _crystalline.end,
        colors: [
          _crystallineMint.withValues(alpha: 0.04),
          _crystallineMist.withValues(alpha: 0.17),
        ],
      ),
    ),
    child: child,
  );
}

ColorScheme lemonColorScheme(
  ColorScheme base, {
  required bool useDefaultAccent,
}) {
  final dark = base.brightness == Brightness.dark;
  final neutral = base.copyWith(
    surface: dark ? const Color(0xFF14191A) : const Color(0xFFF5F7F7),
    surfaceBright: dark ? const Color(0xFF373F40) : Colors.white,
    surfaceContainerLowest: dark ? const Color(0xFF0D1112) : Colors.white,
    surfaceContainerLow:
        dark ? const Color(0xFF191E1F) : const Color(0xFFFAFBFB),
    surfaceContainer: dark ? const Color(0xFF202627) : const Color(0xFFF1F4F4),
    surfaceContainerHigh:
        dark ? const Color(0xFF2A3132) : const Color(0xFFE9EEEE),
    surfaceContainerHighest:
        dark ? const Color(0xFF343C3D) : const Color(0xFFE0E7E6),
    onSurface: dark ? const Color(0xFFEDF3F2) : const Color(0xFF192524),
    onSurfaceVariant: dark ? const Color(0xFFB5C2C0) : const Color(0xFF526462),
    outline: dark ? const Color(0xFF83938F) : const Color(0xFF6C807B),
    outlineVariant: dark ? const Color(0xFF384442) : const Color(0xFFD9E2DF),
  );
  if (!useDefaultAccent) return neutral;

  final accent = ColorScheme.fromSeed(
    seedColor: _mintSeed,
    brightness: base.brightness,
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
    surfaceTint: accent.surfaceTint,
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
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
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
    final scheme = prism.ColorScheme(
      brightness: colors.brightness,
      primary: colors.primary,
      onPrimary: colors.onPrimary,
      primaryContainer: colors.primaryContainer,
      onPrimaryContainer: colors.onPrimaryContainer,
      secondary: colors.secondary,
      onSecondary: colors.onSecondary,
      secondaryContainer: colors.secondaryContainer,
      onSecondaryContainer: colors.onSecondaryContainer,
      tertiary: colors.tertiary,
      onTertiary: colors.onTertiary,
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
      data: prism.ThemeData(colorScheme: scheme, platform: platform),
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
      TargetPlatform.linux =>
        true,
      _ => false,
    };

class LemonHomeBackdrop extends StatelessWidget {
  const LemonHomeBackdrop(
      {super.key, required this.withDock, required this.child});

  final bool withDock;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = prism.ColorScheme.of(context);
    final page = SurfaceLevel.page.colorOf(colors);
    final dark = colors.brightness == Brightness.dark;
    return ColoredBox(
      color: page,
      child: LayoutBuilder(
        builder: (context, constraints) {
          return Stack(
            fit: StackFit.expand,
            children: [
              PositionedDirectional(
                top: 0,
                end: 0,
                width: constraints.maxWidth.clamp(0, 380).toDouble(),
                height: 216,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: const Alignment(0.63, -1.12),
                      radius: 0.88,
                      stops: const [0, 0.44, 1],
                      colors: [
                        _crystallineMint.withValues(alpha: dark ? 0.14 : 0.20),
                        _crystallineMist.withValues(alpha: dark ? 0.07 : 0.11),
                        _crystallineMist.withValues(alpha: 0),
                      ],
                    ),
                  ),
                ),
              ),
              if (withDock)
                Positioned(
                  bottom: 0,
                  left: 0,
                  right: 0,
                  height: 118,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        center: Alignment.bottomCenter,
                        radius: 1.1,
                        colors: [
                          _crystallineMist.withValues(
                              alpha: dark ? 0.12 : 0.15),
                          _crystallineMist.withValues(alpha: 0),
                        ],
                      ),
                    ),
                  ),
                ),
              child,
            ],
          );
        },
      ),
    );
  }
}

bool usesDefaultLemonAccent(int? value) => value == defaultPrimaryColor;
