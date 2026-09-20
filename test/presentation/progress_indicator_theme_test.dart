import 'package:ava/presentation/theme/ava_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter_test/flutter_test.dart';

/// A progress bar has to *look* like progress: the part that is done and the part
/// still to go must be told apart. With the stock Material track colour they were
/// the same accent teal — the bar looked full from the first tick.
void main() {
  testWidgets('the unfilled part of a progress bar is visibly dimmer than the '
      'filled part', (tester) async {
    tester.view.physicalSize = const Size(420, 60);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    const key = Key('bar');

    await tester.pumpWidget(MaterialApp(
      theme: AvaTheme.build(),
      home: const RepaintBoundary(
        key: key,
        child: ColoredBox(
          color: Colors.black,
          child: Center(
            child: SizedBox(
              width: 400,
              child: LinearProgressIndicator(value: 0.25, minHeight: 8),
            ),
          ),
        ),
      ),
    ));
    await tester.pump();

    final (image, data) = (await tester.runAsync(() async {
      final image = await tester
          .renderObject<RenderRepaintBoundary>(find.byKey(key))
          .toImage();
      return (image, (await image.toByteData())!);
    }))!;

    double glow(double x) {
      final y = image.height ~/ 2;
      final at = (y * image.width + x.round()) * 4;
      return [data.getUint8(at), data.getUint8(at + 1), data.getUint8(at + 2)]
          .reduce((a, b) => a > b ? a : b)
          .toDouble();
    }

    final bar = tester.getRect(find.byType(LinearProgressIndicator));
    final done = glow(bar.left + bar.width * 0.10); // inside the first quarter
    final todo = glow(bar.left + bar.width * 0.85); // well past the fill

    expect(done, greaterThan(150), reason: 'the filled part is the accent');
    expect(todo, lessThan(done * 0.4), reason: 'the rest is a dim track');
    expect(todo, greaterThan(0), reason: 'but still drawn, so the length reads');
  });
}
