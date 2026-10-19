// Draws the personal-gear icons in assets/game/glyphs/ (armor, personal
// weapons, attachments, belt items) as filled silhouettes: each part of an
// icon is its own evenodd path, so holes (a visor, vents, a pocket's seam)
// cut only the part they're drawn in and overlapping parts just add up.
// Original drawings for A.V.A (see the folder's CREDITS.md); the fill is left
// unset so the app tints them.
//
//   dart run tool/glyphs/draw_gear_glyphs.dart
//
// Preview: flutter test tool/glyphs/preview_glyphs.dart -> reports/glyph_preview.png
import 'dart:io';
import 'dart:math' as math;


typedef Pt = (double, double);

/// One closed outline: a start point and cubic/line segments.
class Sub {
  Sub(this.start, this.segs);

  final Pt start;

  /// A line is one point, a cubic three.
  final List<List<Pt>> segs;

  Sub map(Pt Function(Pt) f) => Sub(f(start), [for (final s in segs) s.map(f).toList()]);

  String get d {
    String p(Pt q) => '${_f(q.$1)} ${_f(q.$2)}';
    final b = StringBuffer('M${p(start)}');
    for (final s in segs) {
      b.write(s.length == 1 ? 'L${p(s[0])}' : 'C${p(s[0])} ${p(s[1])} ${p(s[2])}');
    }
    return '${b}Z';
  }
}

String _f(double v) {
  final r = (v * 10).roundToDouble() / 10;
  return r == r.roundToDouble() ? r.toInt().toString() : r.toString();
}

const _k = 0.5523;

Sub rect(double x, double y, double w, double h, [double r = 0]) {
  r = math.min(r, math.min(w, h) / 2);
  final c = r * _k;
  if (r == 0) return Sub((x, y), [[(x + w, y)], [(x + w, y + h)], [(x, y + h)]]);
  return Sub((x + r, y), [
    [(x + w - r, y)],
    [(x + w - r + c, y), (x + w, y + r - c), (x + w, y + r)],
    [(x + w, y + h - r)],
    [(x + w, y + h - r + c), (x + w - r + c, y + h), (x + w - r, y + h)],
    [(x + r, y + h)],
    [(x + r - c, y + h), (x, y + h - r + c), (x, y + h - r)],
    [(x, y + r)],
    [(x, y + r - c), (x + r - c, y), (x + r, y)],
  ]);
}

Sub ell(double cx, double cy, double rx, double ry) {
  final a = rx * _k, b = ry * _k;
  return Sub((cx + rx, cy), [
    [(cx + rx, cy + b), (cx + a, cy + ry), (cx, cy + ry)],
    [(cx - a, cy + ry), (cx - rx, cy + b), (cx - rx, cy)],
    [(cx - rx, cy - b), (cx - a, cy - ry), (cx, cy - ry)],
    [(cx + a, cy - ry), (cx + rx, cy - b), (cx + rx, cy)],
  ]);
}

Sub poly(List<Pt> pts) => Sub(pts.first, [for (final q in pts.skip(1)) [q]]);

/// A path written as segments: `[p]` a line, `[c1, c2, p]` a cubic.
Sub path(Pt start, List<List<Pt>> segs) => Sub(start, segs);

/// A part: its outline first, then what's cut out of it (and islands left
/// inside a cut).
typedef Part = List<Sub>;

Part mirror(Part p) => [for (final s in p) s.map((q) => (512 - q.$1, q.$2))];

Part shift(Part p, double dx) => [for (final s in p) s.map((q) => (q.$1 + dx, q.$2))];

Part scale(Part p, double k, [Pt c = (256, 256)]) =>
    [for (final s in p) s.map((q) => (c.$1 + (q.$1 - c.$1) * k, c.$2 + (q.$2 - c.$2) * k))];

Part rotate(Part p, double degrees, [Pt c = (256, 256)]) {
  final a = degrees * math.pi / 180, cs = math.cos(a), sn = math.sin(a);
  return [
    for (final s in p)
      s.map((q) {
        final dx = q.$1 - c.$1, dy = q.$2 - c.$2;
        return (c.$1 + dx * cs - dy * sn, c.$2 + dx * sn + dy * cs);
      }),
  ];
}

String svg(List<Part> parts) => '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 512 512">'
    '${parts.map((p) => '<path fill-rule="evenodd" d="${p.map((s) => s.d).join()}"/>').join()}'
    '</svg>\n';

/// A ring: an outline with its inside cut away, as two subpaths of a part.
List<Sub> ring(Sub outer, Sub inner) => [outer, inner];

// ---------------------------------------------------------------- weapons

List<Part> assaultRifle() => [
      [poly([(34, 216), (120, 222), (120, 264), (62, 304), (34, 304)]), poly([(52, 240), (100, 244), (100, 258), (62, 282)])],
      [rect(112, 206, 228, 58, 6), rect(250, 222, 46, 12, 4)],
      [rect(148, 194, 176, 14)],
      [rect(190, 158, 104, 38, 12), ell(280, 177, 9, 9)],
      [rect(214, 190, 56, 8)],
      [rect(336, 212, 106, 46, 6), rect(352, 226, 18, 10, 3), rect(378, 226, 18, 10, 3), rect(404, 226, 18, 10, 3)],
      [rect(440, 225, 40, 16)],
      [rect(476, 216, 30, 34, 5)],
      [poly([(176, 262), (216, 262), (204, 340), (164, 340)])],
      [poly([(244, 262), (288, 262), (306, 338), (264, 348)])],
      [rect(198, 290, 54, 8)],
    ];

List<Part> rifle() => [
      [poly([(30, 226), (130, 214), (130, 268), (80, 268), (52, 300), (30, 300)]), poly([(48, 236), (112, 228), (112, 254), (70, 256)])],
      [rect(124, 204, 190, 62, 4)],
      [poly([(150, 206), (170, 184), (300, 184), (310, 206)]), rect(190, 191, 90, 8, 4)],
      [rect(310, 208, 140, 44, 4), rect(326, 226, 100, 10, 5)],
      [rect(446, 222, 48, 14)],
      [rect(430, 192, 12, 18)],
      [poly([(170, 266), (208, 266), (196, 340), (158, 340)])],
      [rect(236, 266, 38, 64, 4)],
      [rect(192, 292, 48, 8)],
    ];

List<Part> sniperRifle() => [
      [
        poly([(22, 232), (110, 222), (150, 226), (150, 262), (110, 262), (78, 292), (22, 292)]),
        poly([(40, 244), (104, 236), (104, 252), (60, 276)]),
      ],
      [rect(144, 214, 150, 44, 4), rect(200, 226, 50, 10, 4)],
      [rect(290, 227, 206, 12)],
      [rect(478, 221, 24, 24, 4)],
      [rect(170, 182, 140, 18, 9)],
      [poly([(290, 176), (326, 168), (326, 214), (290, 206)]), ell(320, 191, 3, 16)],
      [rect(150, 178, 26, 26, 6)],
      [rect(226, 168, 16, 16, 3)],
      [rect(190, 198, 12, 18)],
      [rect(272, 198, 12, 18)],
      [poly([(184, 256), (214, 256), (200, 322), (170, 322)])],
      [rect(232, 256, 30, 36, 3)],
      [poly([(390, 238), (398, 238), (430, 330), (420, 332)])],
      [poly([(392, 238), (400, 238), (372, 330), (362, 328)])],
    ];

List<Part> smg() => [
      [rect(120, 196, 250, 60, 8), rect(270, 212, 50, 12, 4)],
      [rect(150, 184, 180, 14)],
      [rect(366, 206, 70, 40, 6), rect(378, 218, 10, 16, 3), rect(396, 218, 10, 16, 3), rect(414, 218, 10, 16, 3)],
      [rect(432, 218, 40, 16)],
      [poly([(88, 204), (124, 204), (124, 242), (88, 252)])],
      [rect(64, 214, 30, 12, 4)],
      [poly([(150, 254), (190, 254), (178, 330), (140, 330)])],
      [rect(222, 254, 36, 100, 4), rect(232, 278, 16, 40, 6)],
      [rect(310, 254, 26, 56, 8)],
      [rect(176, 282, 50, 8)],
    ];

List<Part> pistol() => [
      [
        rect(120, 180, 290, 50, 6),
        rect(140, 190, 6, 30, 2), rect(152, 190, 6, 30, 2), rect(164, 190, 6, 30, 2),
        rect(250, 192, 60, 14, 4),
      ],
      [rect(150, 226, 240, 30, 4)],
      [
        poly([(150, 250), (220, 250), (206, 354), (130, 354), (126, 330)]),
        poly([(162, 272), (206, 272), (196, 334), (150, 334)]),
      ],
      [rect(404, 192, 22, 30, 4)],
      [rect(128, 170, 14, 12)],
      [rect(388, 170, 12, 12)],
      [poly([(220, 254), (290, 254), (270, 296), (226, 296)]), poly([(232, 262), (276, 262), (262, 286), (238, 286)])],
    ];

List<Part> shotgun() => [
      [poly([(28, 224), (126, 216), (126, 262), (70, 300), (28, 300)]), poly([(46, 240), (108, 236), (108, 254), (62, 280)])],
      [rect(120, 206, 150, 56, 6), rect(180, 220, 50, 12, 4)],
      [rect(266, 208, 230, 16, 4)],
      [rect(266, 228, 66, 18, 6)],
      [rect(416, 228, 40, 18, 6)],
      [
        rect(330, 222, 90, 34, 8),
        for (var x = 344.0; x < 404; x += 14) rect(x, 234, 6, 16, 3),
      ],
      [poly([(150, 260), (186, 260), (176, 326), (140, 326)])],
      [rect(184, 282, 44, 8)],
    ];

List<Part> lmg() => [
      [poly([(26, 220), (118, 212), (118, 270), (64, 300), (26, 300)]), poly([(44, 236), (100, 230), (100, 254), (60, 276)])],
      [rect(112, 200, 200, 70, 6)],
      [
        rect(308, 206, 130, 46, 6),
        for (var x = 330.0; x < 420; x += 26) ell(x, 229, 8, 8),
      ],
      [rect(434, 222, 62, 14)],
      [poly([(200, 202), (206, 170), (290, 170), (296, 202)]), poly([(214, 194), (220, 180), (276, 180), (282, 194)])],
      [rect(190, 268, 90, 80, 6), rect(204, 290, 62, 8, 4)],
      [poly([(132, 268), (168, 268), (158, 330), (122, 330)])],
      [poly([(420, 250), (430, 250), (462, 340), (452, 342)])],
      [poly([(422, 250), (432, 250), (404, 340), (394, 338)])],
    ];

// ------------------------------------------------------------------ armor

// helmet, core, arms, legs, the undersuit and the multi-tool are cut from
// drawings instead (tool/figure/cut_pilot.dart, PNGs).

/// A tactical pack, front on: grab handle, a lid with its buckle straps and
/// webbing, a zipped front pocket, side pouches and a roll under it. Grooves
/// are rings cut into the body (a cut outline with the inside left), so the
/// pieces read apart in one colour.
List<Part> backpack() {
  final pouch = <Sub>[rect(94, 226, 40, 148, 14), rect(102, 256, 24, 6, 3), rect(102, 330, 24, 6, 3)];
  return [
    [rect(216, 52, 80, 46, 20), rect(232, 66, 48, 20, 10)],
    [
      rect(140, 90, 232, 320, 42),
      // The lid's edge, its two buckle straps, the webbing under it.
      rect(152, 156, 208, 8, 4),
      rect(196, 100, 12, 50, 5), rect(304, 100, 12, 50, 5),
      for (final x in [188.0, 236.0, 284.0]) rect(x, 182, 40, 9, 4),
      // The front pocket: its groove, then its face, then its zip.
      rect(166, 226, 180, 158, 26), rect(176, 236, 160, 138, 18), rect(194, 262, 124, 7, 3),
      rect(250, 270, 12, 26, 4),
    ],
    pouch,
    mirror(pouch),
    [rect(150, 416, 212, 40, 20), rect(196, 422, 7, 28, 3), rect(309, 422, 7, 28, 3)],
  ];
}

// -------------------------------------------------------------- the belt

List<Part> magazine() => [
      [
        path((200, 140), [
          [(300, 140)],
          [(304, 250), (320, 320), (352, 390)],
          [(258, 418)],
          [(232, 350), (212, 270), (200, 140)],
        ]),
        rect(226, 190, 46, 9, 4), rect(234, 230, 46, 9, 4), rect(244, 270, 46, 9, 4), rect(256, 310, 46, 9, 4),
      ],
      [poly([(248, 410), (356, 382), (362, 404), (254, 432)])],
      [rect(204, 126, 92, 18, 4)],
      [poly([(226, 128), (232, 100), (252, 84), (272, 100), (278, 128)])],
    ];

List<Part> medPen() {
  final plus = poly([
    (308, 238), (324, 238), (324, 248), (334, 248), (334, 264), (324, 264),
    (324, 274), (308, 274), (308, 264), (298, 264), (298, 248), (308, 248),
  ]);
  return [
    for (final p in <Part>[
      [rect(96, 220, 270, 72, 30), rect(140, 242, 116, 28, 14), plus],
      [rect(360, 228, 70, 56, 16)],
      [rect(426, 246, 30, 20, 7)],
      [rect(62, 236, 42, 40, 12)],
    ])
      rotate(p, -40),
  ];
}

List<Part> grenade() => [
      [
        ell(256, 300, 96, 110),
        rect(176, 266, 160, 8, 4), rect(174, 310, 164, 8, 4),
        rect(252, 206, 8, 56, 4), rect(252, 278, 8, 28, 4), rect(252, 322, 8, 60, 4),
      ],
      [rect(216, 170, 80, 40, 10)],
      [poly([(296, 176), (332, 180), (344, 240), (330, 330), (316, 330), (326, 240), (314, 196)])],
      [ell(190, 168, 30, 30), ell(190, 168, 19, 19)],
    ];

List<Part> optic() => [
      [rect(150, 232, 212, 36, 18)],
      [poly([(350, 220), (420, 206), (420, 294), (350, 280)]), ell(410, 250, 6, 34)],
      [poly([(90, 214), (160, 226), (160, 274), (90, 286)]), ell(100, 250, 5, 28)],
      [rect(236, 196, 40, 40, 6), rect(244, 204, 4, 24, 2), rect(254, 204, 4, 24, 2), rect(264, 204, 4, 24, 2)],
      [rect(184, 262, 26, 52, 4)],
      [rect(306, 262, 26, 52, 4)],
      [rect(160, 306, 200, 16, 4)],
    ];

List<Part> barrel() => [
      [rect(110, 206, 300, 100, 30), for (var x = 150.0; x < 384; x += 36) rect(x, 226, 18, 60, 9)],
      [rect(400, 218, 44, 76, 16), ell(432, 256, 6, 12)],
      [rect(76, 226, 44, 60, 8)],
    ];

List<Part> underbarrel() => [
      [rect(140, 196, 232, 30, 6), for (var x = 156.0; x < 350; x += 28) rect(x, 204, 16, 14, 3)],
      [rect(150, 224, 210, 80, 20), rect(186, 244, 8, 40, 4), rect(206, 244, 8, 40, 4), rect(226, 244, 8, 40, 4)],
      [rect(350, 214, 70, 100, 16), ell(408, 264, 6, 34)],
      [rect(110, 250, 46, 28, 10)],
    ];

void main() {
  final glyphs = <String, List<Part>>{
    'assault_rifle': assaultRifle(),
    'rifle': rifle(),
    'sniper_rifle': sniperRifle(),
    'smg': smg(),
    'pistol': [for (final p in pistol()) scale(p, 1.3, (268, 262))],
    'shotgun': shotgun(),
    'lmg': lmg(),
    'backpack': backpack(),
    'magazine': magazine(),
    'med_pen': medPen(),
    'grenade': grenade(),
    'optic': optic(),
    'barrel': barrel(),
    'underbarrel': underbarrel(),
  };
  for (final MapEntry(key: name, value: parts) in glyphs.entries) {
    File('assets/game/glyphs/$name.svg').writeAsStringSync(svg(parts));
  }
  stdout.writeln('wrote ${glyphs.length} glyphs');
}
