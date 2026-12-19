import 'package:ava/presentation/widgets/soft_scroll_edges.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<ScrollController> pumpList(WidgetTester tester, {required int rows}) async {
    final controller = ScrollController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(MaterialApp(
      home: SoftScrollEdges(
        child: ListView(
          controller: controller,
          children: [
            for (var i = 0; i < rows; i++)
              SizedBox(height: 100, child: Text('row $i')),
          ],
        ),
      ),
    ));
    await tester.pump();
    return controller;
  }

  ({double? top, double? bottom}) edges(WidgetTester tester) {
    double? of(bool atTop) => tester
        .widgetList<SoftEdge>(find.byType(SoftEdge))
        .where((e) => e.atTop == atTop)
        .map((e) => e.strength)
        .firstOrNull;
    return (top: of(true), bottom: of(false));
  }

  testWidgets('each end softens only while there is more that way',
      (tester) async {
    final list = await pumpList(tester, rows: 20);
    expect(edges(tester), (top: null, bottom: 1.0));

    list.jumpTo(300);
    await tester.pump();
    expect(edges(tester), (top: 1.0, bottom: 1.0));

    list.jumpTo(list.position.maxScrollExtent);
    await tester.pump();
    expect(edges(tester), (top: 1.0, bottom: null));
  });

  testWidgets('an edge grows in over the first pixels scrolled', (tester) async {
    final list = await pumpList(tester, rows: 20);
    list.jumpTo(12);
    await tester.pump();
    expect(edges(tester).top, 0.5);
  });

  testWidgets('a list that fits has no soft edges', (tester) async {
    await pumpList(tester, rows: 2);
    expect(edges(tester), (top: null, bottom: null));
  });

  testWidgets('a list that grows past the panel softens without a scroll',
      (tester) async {
    await pumpList(tester, rows: 2);
    await pumpList(tester, rows: 20);
    expect(edges(tester), (top: null, bottom: 1.0));
  });

  testWidgets('a reversed list, at rest at its bottom, softens at the top',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: SoftScrollEdges(
        child: ListView(
          reverse: true,
          children: [for (var i = 0; i < 20; i++) const SizedBox(height: 100)],
        ),
      ),
    ));
    await tester.pump();
    expect(edges(tester), (top: 1.0, bottom: null));
  });

  testWidgets('a soft edge never takes a tap', (tester) async {
    var taps = 0;
    await tester.pumpWidget(MaterialApp(
      home: SoftScrollEdges(
        child: ListView(children: [
          for (var i = 0; i < 20; i++)
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => taps++,
              child: const SizedBox(height: 100),
            ),
        ]),
      ),
    ));
    await tester.pump();
    await tester.tapAt(tester.getBottomLeft(find.byType(ListView)) +
        const Offset(200, -5));
    expect(taps, 1);
  });
}
