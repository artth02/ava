/// The figure in the middle of the Loadout tab's body layout: the pilot's
/// drawing (`assets/game/figure/pilot.png`, cut out by
/// `tool/figure/cut_pilot.dart`), split by hand-fitted outlines into head,
/// torso, arms and legs. Each area is tinted by how much of a hit its armor
/// takes off (the suit's black shifts toward the accent, its light linework
/// stays), the hovered one glows, and a tap is tested against the same
/// outlines.
library;

import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../domain/loadout/personal_loadout.dart';

/// The drawing's own size; the layout places the figure in these coordinates.
const Size kBodyFigureSize = Size(272, 616);

const String kPilotFigureAsset = 'assets/game/figure/pilot.png';

/// The drawing, decoded once.
final pilotFigureProvider = FutureProvider<ui.Image>((ref) async {
  final bytes = await rootBundle.load(kPilotFigureAsset);
  final codec = await ui.instantiateImageCodec(bytes.buffer.asUint8List());
  final image = (await codec.getNextFrame()).image;
  if (image.width != kBodyFigureSize.width || image.height != kBodyFigureSize.height) {
    throw StateError('$kPilotFigureAsset is ${image.width}x${image.height}, expected $kBodyFigureSize');
  }
  return image;
});

Path _polygon(List<(double, double)> p) => Path()..addPolygon([for (final (x, y) in p) Offset(x, y)], true);

/// Each area's outline over the drawing, generous so a glow has room.
final Map<BodyArea, Path> _areas = {
  BodyArea.head: _polygon([(78, 0), (198, 0), (198, 100), (172, 118), (100, 118), (76, 100)]),
  BodyArea.arms: Path()
    ..addPath(
        _polygon([(18, 98), (78, 94), (74, 170), (72, 240), (64, 300), (58, 374), (8, 374), (2, 250), (8, 150)]),
        Offset.zero)
    ..addPath(
        _polygon([(196, 94), (256, 98), (266, 150), (270, 250), (264, 374), (212, 374), (206, 300), (200, 240), (198, 170)]),
        Offset.zero),
  BodyArea.legs: Path()
    ..addPath(_polygon([(56, 300), (70, 300), (105, 330), (133, 344), (131, 616), (24, 616), (40, 400)]), Offset.zero)
    ..addPath(_polygon([(139, 344), (170, 330), (204, 300), (222, 304), (236, 400), (246, 616), (141, 616)]), Offset.zero),
  BodyArea.torso: _polygon([
    (76, 94), (100, 118), (172, 118), (196, 94), (200, 170), (200, 240), (206, 300), (170, 330), (136, 344), (105, 330),
    (66, 300), (72, 240), (74, 170),
  ]),
};

/// [area]'s outline over the drawing (figure coordinates).
Path bodyAreaOutline(BodyArea area) => _areas[area]!;

/// The area under [p] (figure coordinates), null outside the figure.
BodyArea? bodyAreaAt(Offset p) {
  for (final area in const [BodyArea.head, BodyArea.arms, BodyArea.legs, BodyArea.torso]) {
    if (_areas[area]!.contains(p)) return area;
  }
  return null;
}

/// An area's fill for [damage] percent taken off a hit: [base] for nothing
/// protecting it, toward [accent] as protection grows (50% and up is full).
Color bodyAreaFill(double? damage, {required Color base, required Color accent}) {
  if (damage == null) return base;
  final t = (damage / 50).clamp(0.0, 1.0);
  return Color.lerp(base, accent, 0.12 + 0.48 * t)!;
}

/// The drawing's black becomes [dark]; its white stays white.
ColorFilter _shade(Color dark) {
  final r = dark.r, g = dark.g, b = dark.b;
  return ColorFilter.matrix([
    1 - r, 0, 0, 0, r * 255, //
    0, 1 - g, 0, 0, g * 255,
    0, 0, 1 - b, 0, b * 255,
    0, 0, 0, 1, 0,
  ]);
}

class BodyFigurePainter extends CustomPainter {
  BodyFigurePainter({
    required this.image,
    required this.protection,
    required this.backpack,
    required this.highlight,
    required this.base,
    required this.accent,
    required this.outline,
  });

  /// The drawing; nothing is painted until it has loaded.
  final ui.Image? image;

  /// Damage taken off per area, percent; an area missing has nothing on it.
  final Map<BodyArea, double> protection;

  /// Whether a backpack is worn. The drawing always shows one, so this
  /// changes nothing on the figure; the round slot says it.
  final bool backpack;

  /// Areas that glow in [accent] (the hovered slot's).
  final Set<BodyArea> highlight;

  /// The suit with nothing on it.
  final Color base;
  final Color accent;

  /// The rim light that keeps the black suit off a dark ground.
  final Color outline;

  @override
  void paint(Canvas canvas, Size size) {
    final img = image;
    if (img == null) return;
    canvas.save();
    canvas.scale(size.width / kBodyFigureSize.width);
    canvas.drawImage(
      img,
      Offset.zero,
      Paint()
        ..colorFilter = ColorFilter.mode(outline.withValues(alpha: 0.35), BlendMode.srcIn)
        ..imageFilter = ui.ImageFilter.blur(sigmaX: 2.5, sigmaY: 2.5),
    );
    canvas.drawImage(img, Offset.zero, Paint()..colorFilter = _shade(base));
    for (final area in const [BodyArea.legs, BodyArea.torso, BodyArea.arms, BodyArea.head]) {
      final lit = highlight.contains(area);
      if (protection[area] == null && !lit) continue;
      canvas.save();
      canvas.clipPath(_areas[area]!);
      if (lit) {
        canvas.drawImage(
          img,
          Offset.zero,
          Paint()
            ..colorFilter = ColorFilter.mode(accent.withValues(alpha: 0.75), BlendMode.srcIn)
            ..imageFilter = ui.ImageFilter.blur(sigmaX: 6, sigmaY: 6),
        );
      }
      var dark = bodyAreaFill(protection[area], base: base, accent: accent);
      if (lit) dark = Color.lerp(dark, accent, 0.3)!;
      canvas.drawImage(img, Offset.zero, Paint()..colorFilter = _shade(dark));
      canvas.restore();
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(BodyFigurePainter old) =>
      old.image != image ||
      old.backpack != backpack ||
      old.base != base ||
      old.accent != accent ||
      old.outline != outline ||
      !_sameMap(old.protection, protection) ||
      old.highlight.length != highlight.length ||
      !old.highlight.containsAll(highlight);

  static bool _sameMap(Map<BodyArea, double> a, Map<BodyArea, double> b) =>
      a.length == b.length && a.entries.every((e) => b[e.key] == e.value);
}
