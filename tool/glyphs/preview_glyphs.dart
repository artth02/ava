// A contact sheet of the drawn gear icons and the Loadout figure, for
// checking them by eye after `dart run tool/glyphs/draw_gear_glyphs.dart`:
//
//   flutter test tool/glyphs/preview_glyphs.dart   -> reports/glyph_preview.png
import 'dart:io';
import 'dart:ui' as ui;

import 'package:ava/game/domain/loadout/personal_loadout.dart';
import 'package:ava/game/presentation/screens/loadout/body_figure.dart';
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';

const _glyphs = [
  'assault_rifle', 'rifle', 'sniper_rifle', 'smg', 'pistol', 'shotgun', 'lmg',
  'helmet', 'core', 'arms', 'legs', 'undersuit', 'backpack',
  'magazine', 'med_pen', 'grenade', 'multi_tool', 'optic', 'barrel', 'underbarrel',
];

void main() {
  testWidgets('glyph preview', (tester) async {
    await tester.runAsync(() async {
      const cell = 140.0, cols = 7;
      final rows = (_glyphs.length / cols).ceil();
      const figureW = 217.6, figureH = 492.8;
      final codec = await ui.instantiateImageCodec(File(kPilotFigureAsset).readAsBytesSync());
      final pilot = (await codec.getNextFrame()).image;
      final width = cols * cell;
      final height = rows * cell + figureH + 40;
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, width, height));
      canvas.drawRect(Rect.fromLTWH(0, 0, width, height), Paint()..color = const Color(0xFF15232C));

      for (final (i, name) in _glyphs.indexed) {
        final x = (i % cols) * cell, y = (i ~/ cols) * cell;
        canvas.drawRect(Rect.fromLTWH(x + 6, y + 6, cell - 12, cell - 12), Paint()..color = const Color(0xFF1A2731));
        canvas.save();
        canvas.translate(x + 14, y + 14);
        final tint = Paint()..colorFilter = const ColorFilter.mode(Color(0xFFE3EEF2), BlendMode.srcIn);
        final png = File('assets/game/glyphs/$name.png');
        if (png.existsSync()) {
          // Cut from the figure's drawing.
          final image = (await (await ui.instantiateImageCodec(png.readAsBytesSync())).getNextFrame()).image;
          final box = Rect.fromLTWH(0, 0, cell - 28, cell - 28);
          canvas.drawImageRect(image, Rect.fromLTWH(0, 0, image.width * 1.0, image.height * 1.0), box,
              tint..filterQuality = FilterQuality.medium);
        } else {
          final info = await vg.loadPicture(SvgFileLoader(File('assets/game/glyphs/$name.svg')), null);
          canvas.scale((cell - 28) / info.size.width);
          canvas.saveLayer(null, tint);
          canvas.drawPicture(info.picture);
          canvas.restore();
          info.picture.dispose();
        }
        canvas.restore();
      }

      final top = rows * cell + 20;
      const looks = <(Map<BodyArea, double>, bool, Set<BodyArea>)>[
        ({}, false, {}),
        ({BodyArea.head: 40, BodyArea.torso: 30, BodyArea.arms: 25, BodyArea.legs: 25}, true, {BodyArea.arms}),
        ({BodyArea.head: 50, BodyArea.torso: 50, BodyArea.arms: 50, BodyArea.legs: 50}, false, {}),
        ({}, false, {}),
      ];
      for (final (i, (protection, backpack, lit)) in looks.indexed) {
        canvas.save();
        canvas.translate(20 + i * (figureW + 30), top);
        BodyFigurePainter(
          image: pilot,
          protection: protection,
          backpack: backpack,
          highlight: lit,
          base: const Color(0xFF0E161C),
          accent: const Color(0xFF4FE0A0),
          outline: const Color(0xFFB9CDD5),
        ).paint(canvas, const Size(figureW, figureH));
        // The last one shows the areas' outlines, to check them against the drawing.
        if (i == looks.length - 1) {
          canvas.scale(figureW / kBodyFigureSize.width);
          const colors = [Color(0xFFFF5050), Color(0xFF50A0FF), Color(0xFFFFD040), Color(0xFF50FF90)];
          for (final (j, area) in BodyArea.values.indexed) {
            canvas.drawPath(
                bodyAreaOutline(area),
                Paint()
                  ..style = PaintingStyle.stroke
                  ..strokeWidth = 1.5
                  ..color = colors[j]);
          }
        }
        canvas.restore();
      }

      final image = await recorder.endRecording().toImage(width.toInt(), height.toInt());
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      Directory('reports').createSync();
      File('reports/glyph_preview.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
  });
}
