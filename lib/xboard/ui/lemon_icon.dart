import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

enum LemonGlyph {
  home('home'),
  homeOutline('home-outline'),
  next('chevron.right'),
  back('chevron.left'),
  search('appbar.search'),
  menu('appbar.menu');

  const LemonGlyph(this.assetName);
  final String assetName;
}

/// A monochrome glyph painted at the control's established icon size.
class LemonIcon extends StatelessWidget {
  const LemonIcon(this.glyph, {super.key, this.size, this.color});

  final LemonGlyph glyph;
  final double? size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final iconTheme = IconTheme.of(context);
    final extent = size ?? iconTheme.size ?? 24;
    final foreground =
        color ?? iconTheme.color ?? Theme.of(context).colorScheme.onSurface;
    return SvgPicture.asset(
      'assets/images/ink/${glyph.assetName}.svg',
      width: extent,
      height: extent,
      colorFilter: ColorFilter.mode(foreground, BlendMode.srcIn),
      matchTextDirection: glyph == LemonGlyph.next || glyph == LemonGlyph.back,
      excludeFromSemantics: true,
    );
  }
}
