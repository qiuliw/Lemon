import 'package:fl_clash/l10n/l10n.dart';
import 'package:flutter/widgets.dart';
import 'package:prism_ui/icons/glyph.dart';
import 'package:prism_ui/navigation_dock.dart';
import 'package:prism_ui/theme_data.dart' as prism;

const _homeGlyph = Glyph([
  GlyphPath(
      'M3.5 10.5L12 3.5L20.5 10.5V19.5Q20.5 20.5 19.5 20.5H4.5Q3.5 20.5 3.5 19.5Z'),
  GlyphPath('M9 20.5V15Q9 14 10 14H14Q15 14 15 15V20.5',
      role: GlyphRole.detail),
]);

const _inviteGlyph = Glyph([
  GlyphCircle(9, 7.5, 3.5),
  GlyphPath('M2.5 20V18A4 4 0 0 1 6.5 14H11.5A4 4 0 0 1 15.5 18V20Z'),
  GlyphPath('M19 9V16M15.5 12.5H22.5', role: GlyphRole.detail),
]);

class MobileNavigationBar extends StatelessWidget {
  const MobileNavigationBar({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;

  @override
  Widget build(BuildContext context) {
    final labels = AppLocalizations.of(context);
    const captionLineHeight = 15.0;
    final textScaler = MediaQuery.textScalerOf(context);
    final captionGrowth =
        (textScaler.scale(captionLineHeight) - captionLineHeight)
            .clamp(0.0, double.infinity);
    final theme = prism.Theme.of(context);
    final colors = theme.colorScheme;
    final translucent = colors.brightness == Brightness.dark
        ? colors.copyWith(
            surfaceContainerHigh:
                colors.surfaceContainerHigh.withValues(alpha: 0.64),
            surfaceContainerHighest:
                colors.surfaceContainerHighest.withValues(alpha: 0.56),
          )
        : colors.copyWith(
            surfaceBright: colors.surfaceBright.withValues(alpha: 0.56),
            surfaceContainer: colors.surfaceContainer.withValues(alpha: 0.68),
          );
    return prism.Theme(
      data: theme.copyWith(colorScheme: translucent),
      child: SafeArea(
        top: false,
        minimum: const EdgeInsets.fromLTRB(12, 4, 12, 8),
        child: Center(
          heightFactor: 1,
          child: SizedBox(
            width: 168,
            height: 54 + captionGrowth,
            child: FloatingNavigationBar(
              selectedIndex: selectedIndex,
              onSelected: onDestinationSelected,
              destinations: [
                NavigationDockDestination(
                    glyph: _homeGlyph, label: labels.xboardHome),
                NavigationDockDestination(
                    glyph: _inviteGlyph, label: labels.invite),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
