// Cuts the Loadout figure out of the pilot's drawing (tool/figure/pilot_source.png,
// made and given to the project by its author): the crop around the pilot,
// the white sky and the rocks under the boots made transparent, the suit's
// black and its light linework kept. The helmet, core, arms and legs icons
// are cut from it too, and the multi-tool and undersuit icons from their own
// drawings (tool/figure/multi_tool_source.webp, undersuit_source.png; same
// author).
//
//   flutter test tool/figure/cut_pilot.dart
//     -> assets/game/figure/pilot.png,
//        assets/game/glyphs/{helmet,core,arms,legs,multi_tool,undersuit}.png
//
// `--dart-define=AVA_FIGURE_RAW=true` writes the plain crop to
// reports/pilot_crop.png instead, for reading coordinates off.
import 'dart:collection';
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:ava/game/domain/loadout/personal_loadout.dart';
import 'package:ava/game/presentation/screens/loadout/body_figure.dart';
import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';

/// The pilot in the source, in source pixels.
const _crop = (left: 236, top: 52, width: 272, height: 616);

/// Below this row (crop pixels) the rocks start; there only the boots stay.
const _groundRow = 518;

/// The boots below [_groundRow], outlined by hand (crop pixels; read off
/// reports/pilot_feet.png).
const _boots = <List<(double, double)>>[
  [(55, 514), (100, 514), (94, 545), (93, 565), (93, 585), (82, 604), (68, 607), (40, 606), (38, 598), (44, 586), (52, 566), (57, 545)],
  [(160, 514), (214, 514), (212, 545), (214, 565), (222, 585), (232, 598), (226, 606), (196, 607), (178, 604), (174, 585), (176, 560), (172, 540)],
];

bool _inPoly(List<(double, double)> poly, double x, double y) {
  var hit = false;
  for (var i = 0, j = poly.length - 1; i < poly.length; j = i++) {
    final a = poly[i], b = poly[j];
    if ((a.$2 > y) != (b.$2 > y) && x < (b.$1 - a.$1) * (y - a.$2) / (b.$2 - a.$2) + a.$1) hit = !hit;
  }
  return hit;
}

void main() {
  testWidgets('cut the pilot', (tester) async {
    await tester.runAsync(() async {
      final codec = await ui.instantiateImageCodec(File('tool/figure/pilot_source.png').readAsBytesSync());
      final source = (await codec.getNextFrame()).image;
      final rgba = (await source.toByteData(format: ui.ImageByteFormat.rawRgba))!.buffer.asUint8List();
      final w = _crop.width, h = _crop.height;
      final out = Uint8List(w * h * 4);
      for (var y = 0; y < h; y++) {
        for (var x = 0; x < w; x++) {
          final s = ((y + _crop.top) * source.width + x + _crop.left) * 4;
          out.setRange((y * w + x) * 4, (y * w + x) * 4 + 4, rgba, s);
        }
      }
      if (const bool.fromEnvironment('AVA_FIGURE_RAW')) await _feet(await _decode(out, w, h), w, h);
      if (!const bool.fromEnvironment('AVA_FIGURE_RAW')) {
        _cut(out, w, h);
        await _armorIcons(out, w, h);
        await _multiTool();
        await _undersuit();
      }
      final image = await _decode(out, w, h);
      final png = (await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List();
      final path = const bool.fromEnvironment('AVA_FIGURE_RAW') ? 'reports/pilot_crop.png' : 'assets/game/figure/pilot.png';
      File(path)
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync(png);
      // How it sits on the Loadout's dark ground.
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      canvas.drawRect(ui.Rect.fromLTWH(0, 0, w * 2.0, h * 1.0), ui.Paint()..color = const ui.Color(0xFF15232C));
      canvas.drawImage(image, ui.Offset.zero, ui.Paint());
      canvas.drawRect(ui.Rect.fromLTWH(w * 1.0, 0, w * 1.0, h * 1.0), ui.Paint()..color = const ui.Color(0xFFE3EEF2));
      canvas.drawImage(image, ui.Offset(w * 1.0, 0), ui.Paint());
      final preview = await recorder.endRecording().toImage(w * 2, h);
      File('reports/pilot_preview.png')
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync((await preview.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
    });
  });
}

int _luma(Uint8List p, int i) => (p[i] * 299 + p[i + 1] * 587 + p[i + 2] * 114) ~/ 1000;

/// The sky: every light pixel reached from the crop's edge without crossing
/// the suit's black outline. The rocks: every pixel below the ground row
/// outside the boots. Both go transparent; what's left keeps its grey as
/// alpha-premultiplied white-on-black, so the linework stays light.
void _cut(Uint8List p, int w, int h) =>
    _clearSky(p, w, h, ground: (x, y) => y >= _groundRow && !_boots.any((b) => _inPoly(b, x + 0.5, y + 0.5)));

/// Makes the sky transparent: every light pixel reached from the edge
/// without crossing a dark outline, plus every [ground] pixel. The cleared
/// ground counts as open sky, so light the rocks close off from the edge
/// (between the legs) is reached through it.
void _clearSky(Uint8List p, int w, int h, {bool Function(int x, int y)? ground}) {
  final isGround = ground ?? (_, _) => false;
  final sky = Uint8List(w * h);
  final queue = Queue<int>();
  void seed(int x, int y) {
    final i = y * w + x;
    if (sky[i] == 0 && (isGround(x, y) || _luma(p, i * 4) > 128)) {
      sky[i] = 1;
      queue.add(i);
    }
  }

  for (var x = 0; x < w; x++) {
    seed(x, 0);
    seed(x, h - 1);
  }
  for (var y = 0; y < h; y++) {
    seed(0, y);
    seed(w - 1, y);
  }
  while (queue.isNotEmpty) {
    final i = queue.removeFirst();
    final x = i % w, y = i ~/ w;
    if (x > 0) seed(x - 1, y);
    if (x < w - 1) seed(x + 1, y);
    if (y > 0) seed(x, y - 1);
    if (y < h - 1) seed(x, y + 1);
  }
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final i = y * w + x;
      if (sky[i] == 1) {
        p[i * 4 + 3] = 0;
      }
    }
  }
}

Path _poly(List<(double, double)> p) => Path()..addPolygon([for (final (x, y) in p) Offset(x, y)], true);

/// The pixels of [p] that [keep] picks (and the sky didn't take), as an
/// icon's shape: white on transparent, the app tints it. With [dark] the
/// drawing's black is the shape and its light linework fades out into holes
/// (the pilot, the multi-tool); otherwise its white is the shape and the
/// black lines are the holes (the undersuit's line drawing).
({Uint8List mask, Rect bounds}) _shape(Uint8List p, int w, int h, bool Function(int x, int y) keep, {bool dark = true}) {
  final mask = Uint8List(w * h * 4);
  var minX = w, minY = h, maxX = -1, maxY = -1;
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final i = (y * w + x) * 4;
      if (p[i + 3] == 0 || !keep(x, y)) continue;
      final l = _luma(p, i);
      final a = (dark ? (200 - l) * 255 ~/ 140 : (l - 70) * 255 ~/ 130).clamp(0, 255);
      if (a == 0) continue;
      mask.setAll(i, [255, 255, 255, a]);
      if (x < minX) minX = x;
      if (y < minY) minY = y;
      if (x > maxX) maxX = x;
      if (y > maxY) maxY = y;
    }
  }
  if (maxX < 0) throw StateError('nothing left to cut');
  return (mask: mask, bounds: Rect.fromLTRB(minX * 1.0, minY * 1.0, maxX + 1.0, maxY + 1.0));
}

/// [shape] fitted into the icon's 256 px square, centred, written as
/// assets/game/glyphs/[name].png. With [pair] it's drawn twice, the second
/// mirrored, [gap] (source pixels) apart: a frontal pair from one side.
Future<void> _writeIcon(String name, ({Uint8List mask, Rect bounds}) shape, int w, int h,
    {bool pair = false, double gap = 0}) async {
  final piece = await _decode(shape.mask, w, h);
  final b = shape.bounds;
  const side = 256.0, room = 236.0;
  final total = pair ? b.width * 2 + gap : b.width;
  final k = room / (total > b.height ? total : b.height);
  final left = (side - total * k) / 2, top = (side - b.height * k) / 2;
  final paint = ui.Paint()..filterQuality = ui.FilterQuality.high;
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  canvas.drawImageRect(piece, b, Rect.fromLTWH(left, top, b.width * k, b.height * k), paint);
  if (pair) {
    canvas
      ..save()
      ..translate(left + total * k, 0)
      ..scale(-1, 1)
      ..drawImageRect(piece, b, Rect.fromLTWH(0, top, b.width * k, b.height * k), paint)
      ..restore();
  }
  final icon = await recorder.endRecording().toImage(side.toInt(), side.toInt());
  File('assets/game/glyphs/$name.png')
      .writeAsBytesSync((await icon.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
}

/// The armor icons, cut from the pilot so they match the figure. The helmet
/// is an ellipse round the helmet alone (no collar, no backpack corners);
/// the core is the chest without the backpack over the shoulders; the arms
/// are the left arm, traced along its own edge, and its mirror image, a
/// frontal pair.
Future<void> _armorIcons(Uint8List cut, int w, int h) async {
  Future<void> icon(String name, Path area, {bool pair = false}) => _writeIcon(
      name, _shape(cut, w, h, (x, y) => area.contains(Offset(x + 0.5, y + 0.5))), w, h, pair: pair, gap: 6);
  await icon('helmet', Path()..addOval(Rect.fromCenter(center: const Offset(136, 58), width: 114, height: 114)));
  await icon(
      'core',
      _poly([
        (86, 116), (104, 122), (168, 122), (186, 116), (196, 170), (198, 240), (204, 300), (170, 330), (136, 344),
        (102, 330), (68, 300), (74, 240), (76, 170),
      ]));
  await icon(
      'arms',
      _poly([
        (46, 118), (66, 104), (80, 112), (78, 150), (72, 190), (64, 215), (56, 245), (52, 290), (50, 320), (50, 345),
        (46, 362), (36, 374), (28, 376), (18, 364), (10, 330), (10, 290), (14, 245), (22, 210), (30, 165), (36, 138),
      ]),
      pair: true);
  await icon('legs', bodyAreaOutline(BodyArea.legs));
}

Future<({Uint8List rgba, int width, int height})> _load(String path, {Rect? crop}) async {
  final source = (await (await ui.instantiateImageCodec(File(path).readAsBytesSync())).getNextFrame()).image;
  final all = (await source.toByteData(format: ui.ImageByteFormat.rawRgba))!.buffer.asUint8List();
  final c = crop ?? Rect.fromLTWH(0, 0, source.width * 1.0, source.height * 1.0);
  final w = c.width.toInt(), h = c.height.toInt(), l = c.left.toInt(), t = c.top.toInt();
  final out = Uint8List(w * h * 4);
  for (var y = 0; y < h; y++) {
    out.setRange(y * w * 4, (y + 1) * w * 4, all, ((y + t) * source.width + l) * 4);
  }
  return (rgba: out, width: w, height: h);
}

/// The multi-tool, from its drawing (tool/figure/multi_tool_source.webp):
/// the sky goes, and below row 560 (source pixels) the rocks, which only the
/// grip and the tool's underside stand in front of (outlined by hand, read
/// off `tool/figure/grid.dart`).
Future<void> _multiTool() async {
  const crop = Rect.fromLTWH(244, 100, 984, 525);
  final src = await _load('tool/figure/multi_tool_source.webp', crop: crop);
  const underside = [(300.0, 560.0), (359.0, 600.0), (357.0, 622.0), (432.0, 622.0), (452.0, 594.0), (800.0, 596.0), (822.0, 580.0), (840.0, 560.0)];
  _clearSky(src.rgba, src.width, src.height,
      ground: (x, y) => y + crop.top >= 560 && !_inPoly(underside, x + crop.left + 0.5, y + crop.top + 0.5));
  await _writeIcon('multi_tool', _shape(src.rgba, src.width, src.height, (x, y) => true), src.width, src.height);
}

/// The undersuit, from its line drawing (tool/figure/undersuit_source.png):
/// the suit's white is the shape, its lines the detail.
Future<void> _undersuit() async {
  final src = await _load('tool/figure/undersuit_source.png');
  _clearSky(src.rgba, src.width, src.height);
  await _writeIcon('undersuit', _shape(src.rgba, src.width, src.height, (x, y) => true, dark: false), src.width,
      src.height);
}

/// The crop's last rows at 3x with a 10-pixel grid (labels every 50), for
/// drawing the boots.
Future<void> _feet(ui.Image crop, int w, int h) async {
  const top = 480, k = 3.0;
  final rh = h - top;
  final recorder = ui.PictureRecorder();
  final canvas = ui.Canvas(recorder);
  canvas.drawImageRect(crop, ui.Rect.fromLTWH(0, top.toDouble(), w.toDouble(), rh.toDouble()),
      ui.Rect.fromLTWH(0, 0, w * k, rh * k), ui.Paint()..filterQuality = ui.FilterQuality.none);
  for (var x = 0; x <= w; x += 10) {
    canvas.drawLine(ui.Offset(x * k, 0), ui.Offset(x * k, rh * k),
        ui.Paint()..color = x % 50 == 0 ? const ui.Color(0xFFFF2020) : const ui.Color(0x8820A0FF));
  }
  for (var y = top; y <= h; y += 10) {
    canvas.drawLine(ui.Offset(0, (y - top) * k), ui.Offset(w * k, (y - top) * k),
        ui.Paint()..color = y % 50 == 0 ? const ui.Color(0xFFFF2020) : const ui.Color(0x8820A0FF));
  }
  final image = await recorder.endRecording().toImage((w * k).toInt(), (rh * k).toInt());
  File('reports/pilot_feet.png').writeAsBytesSync((await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
}

Future<ui.Image> _decode(Uint8List rgba, int w, int h) async {
  final buffer = await ui.ImmutableBuffer.fromUint8List(rgba);
  final descriptor = ui.ImageDescriptor.raw(buffer, width: w, height: h, pixelFormat: ui.PixelFormat.rgba8888);
  final codec = await descriptor.instantiateCodec();
  return (await codec.getNextFrame()).image;
}
