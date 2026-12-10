import 'package:prism_ui/icons/glyph.dart';

abstract final class LemonNavigationGlyphs {
  static const home = Glyph([
    GlyphPath(
      'M3.5 10.5L12 3.5L20.5 10.5V19.5Q20.5 20.5 19.5 20.5H4.5Q3.5 20.5 3.5 19.5Z',
    ),
    GlyphPath(
      'M9 20.5V15Q9 14 10 14H14Q15 14 15 15V20.5',
      role: GlyphRole.detail,
    ),
  ]);

  static const plans = Glyph([
    GlyphBox(3, 6, 21, 18, 3),
    GlyphPath('M3 10H21M7 14H11', role: GlyphRole.detail),
  ]);

  static const _supportShapes = [
    GlyphPath('M4 13V11A8 8 0 0 1 20 11V13M20 17Q20 21 14 21'),
    GlyphBox(3, 11, 7.5, 17, 2),
    GlyphBox(16.5, 11, 21, 17, 2),
  ];

  static const support = Glyph(_supportShapes);

  static const supportUnread = Glyph([
    ..._supportShapes,
    GlyphCircle(21, 4, 2.1, solid: true),
  ]);

  static const invite = Glyph([
    GlyphCircle(9, 7.5, 3.5),
    GlyphPath('M2.5 20V18A4 4 0 0 1 6.5 14H11.5A4 4 0 0 1 15.5 18V20Z'),
    GlyphPath('M19 9V16M15.5 12.5H22.5', role: GlyphRole.detail),
  ]);
}
