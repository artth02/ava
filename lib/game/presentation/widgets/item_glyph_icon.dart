import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../domain/lore/item_glyph.dart';

/// The glyphs cut from drawings (`tool/figure/cut_pilot.dart`): the armor
/// from the Loadout figure's, so they match it, the multi-tool and the
/// undersuit from their own. Pictures, not vectors.
const _drawnGlyphs = {
  ItemGlyph.helmet,
  ItemGlyph.core,
  ItemGlyph.arms,
  ItemGlyph.legs,
  ItemGlyph.multiTool,
  ItemGlyph.undersuit,
};

/// The bundled picture of each [ItemGlyph], under `assets/game/glyphs/`
/// (who drew which: the folder's CREDITS.md). Two glyphs share a
/// silhouette where the set has no better one. The ship parts are Star
/// Citizen's own icons, so the Hangar reads like the game.
String itemGlyphAsset(ItemGlyph g) {
  final file = switch (g) {
    ItemGlyph.scattergun => 'shotgun',
    _ => g.name.replaceAllMapped(RegExp('[A-Z]'), (m) => '_${m[0]!.toLowerCase()}'),
  };
  return 'assets/game/glyphs/$file.${_drawnGlyphs.contains(g) ? 'png' : 'svg'}';
}

/// [glyph] drawn in one [color], [size] square.
class ItemGlyphIcon extends StatelessWidget {
  const ItemGlyphIcon(this.glyph, {super.key, required this.size, required this.color});

  final ItemGlyph glyph;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final asset = itemGlyphAsset(glyph);
    if (asset.endsWith('.png')) {
      return Image.asset(
        asset,
        width: size,
        height: size,
        color: color,
        colorBlendMode: BlendMode.srcIn,
        filterQuality: FilterQuality.medium,
      );
    }
    return SvgPicture.asset(
      asset,
      width: size,
      height: size,
      colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
    );
  }
}
