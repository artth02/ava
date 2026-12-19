import 'dart:ui' as ui;

import 'package:ava/presentation/theme/ava_theme.dart';
import 'package:ava/presentation/widgets/gradient_blur.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter_test/flutter_test.dart';

void main() {
  const width = 80, height = 120;

  /// The red channel down the pixel column [x], with [GradientBlur] over thin
  /// upright light bars on the panel's colour: whatever changes down the
  /// column is the effect's own doing.
  Future<List<int>> column(WidgetTester tester, int x,
      {bool towardTop = false}) async {
    tester.view.physicalSize = const Size(200, 200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const key = ValueKey('shot');
    await tester.pumpWidget(Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: RepaintBoundary(
          key: key,
          child: SizedBox(
            width: width * 1.0,
            height: height * 1.0,
            child: Stack(fit: StackFit.expand, children: [
              ColoredBox(color: AvaTheme.surface),
              Row(children: [
                for (var i = 0; i < 5; i++) ...const [
                  SizedBox(width: 12),
                  SizedBox(
                      width: 4,
                      height: 120,
                      child: ColoredBox(color: Color(0xFFFFFFFF))),
                ],
              ]),
              GradientBlur(sigma: 7, tint: 0.5, towardTop: towardTop),
            ]),
          ),
        ),
      ),
    ));
    final bytes = await tester.runAsync(() async {
      final image = await tester
          .renderObject<RenderRepaintBoundary>(find.byKey(key))
          .toImage();
      return (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
    });
    return [for (var y = 0; y < height; y++) bytes!.getUint8((y * width + x) * 4)];
  }

  testWidgets('starts from nothing and grows with no line across it',
      (tester) async {
    final bar = await column(tester, 46); // inside the third bar
    expect(bar.first, 255);
    expect(bar.last, lessThan(90));
    // 200 levels over 120 rows: at most 6 a row as measured. The stacked bands
    // this replaced jumped 48 from one row to the next, at every band.
    for (var y = 1; y < height; y++) {
      expect((bar[y] - bar[y - 1]).abs(), lessThanOrEqualTo(8),
          reason: 'a line at row $y');
    }
  });

  testWidgets('toward the top it is the same, upside down', (tester) async {
    final down = await column(tester, 46);
    final up = await column(tester, 46, towardTop: true);
    for (var y = 0; y < height; y++) {
      expect(up[height - 1 - y], closeTo(down[y], 2));
    }
  });
}
