// A region of a source drawing, enlarged, with a pixel grid (thin every 10,
// red every 50, in the source's own pixels), for reading cut-out outlines
// off it:
//
//   flutter test tool/figure/grid.dart --dart-define=AVA_GRID=<file>,<x>,<y>,<w>,<h>,<scale>
//     -> reports/grid.png
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('grid', (tester) async {
    await tester.runAsync(() async {
      final args = const String.fromEnvironment('AVA_GRID').split(',');
      if (args.length != 6) throw ArgumentError('AVA_GRID=<file>,<x>,<y>,<w>,<h>,<scale>');
      final file = args[0];
      final [x, y, w, h] = [for (final a in args.sublist(1, 5)) int.parse(a)];
      final k = double.parse(args[5]);
      final source = (await (await ui.instantiateImageCodec(File(file).readAsBytesSync())).getNextFrame()).image;
      final recorder = ui.PictureRecorder();
      final canvas = ui.Canvas(recorder);
      canvas.drawRect(ui.Rect.fromLTWH(0, 0, w * k, h * k), ui.Paint()..color = const ui.Color(0xFF808080));
      canvas.drawImageRect(source, ui.Rect.fromLTWH(x * 1.0, y * 1.0, w * 1.0, h * 1.0),
          ui.Rect.fromLTWH(0, 0, w * k, h * k), ui.Paint()..filterQuality = ui.FilterQuality.none);
      ui.Paint line(int v) => ui.Paint()..color = v % 50 == 0 ? const ui.Color(0xFFFF2020) : const ui.Color(0x6620A0FF);
      for (var gx = (x ~/ 10 + 1) * 10; gx < x + w; gx += 10) {
        canvas.drawLine(ui.Offset((gx - x) * k, 0), ui.Offset((gx - x) * k, h * k), line(gx));
      }
      for (var gy = (y ~/ 10 + 1) * 10; gy < y + h; gy += 10) {
        canvas.drawLine(ui.Offset(0, (gy - y) * k), ui.Offset(w * k, (gy - y) * k), line(gy));
      }
      final image = await recorder.endRecording().toImage((w * k).toInt(), (h * k).toInt());
      File('reports/grid.png')
        ..parent.createSync(recursive: true)
        ..writeAsBytesSync((await image.toByteData(format: ui.ImageByteFormat.png))!.buffer.asUint8List());
    });
  });
}
