import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../domain/lore/item_glyph.dart';

/// The bundled picture of each [ItemGlyph], under `assets/game/glyphs/`
/// (game-icons.net, CC BY 3.0; authors in the folder's CREDITS.md). Two
/// glyphs share a silhouette where the set has no better one.
String itemGlyphAsset(ItemGlyph g) {
  final file = switch (g) {
    ItemGlyph.scattergun => 'shotgun',
    ItemGlyph.missileRack => 'rocket_launcher',
    _ => g.name.replaceAllMapped(RegExp('[A-Z]'), (m) => '_${m[0]!.toLowerCase()}'),
  };
  return 'assets/game/glyphs/$file.svg';
}

/// [glyph] drawn in one [color], [size] square.
class ItemGlyphIcon extends StatelessWidget {
  const ItemGlyphIcon(this.glyph, {super.key, required this.size, required this.color});

  final ItemGlyph glyph;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
        itemGlyphAsset(glyph),
        width: size,
        height: size,
        colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
      );
}
