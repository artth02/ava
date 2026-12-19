import 'package:ava/presentation/widgets/smooth_scroll.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<ScrollPosition> pumpList(WidgetTester tester,
      {bool still = false, VoidCallback? onTap}) async {
    await tester.pumpWidget(MaterialApp(
      home: MediaQuery(
        data: MediaQueryData(disableAnimations: still),
        child: SmoothScroll(
          child: ListView(
            children: [
              for (var i = 0; i < 30; i++)
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onTap,
                  child: SizedBox(height: 100, child: Text('row $i')),
                ),
            ],
          ),
        ),
      ),
    ));
    return tester.state<ScrollableState>(find.byType(Scrollable)).position;
  }

  Future<void> wheel(WidgetTester tester, double dy) =>
      tester.sendEventToBinding(PointerScrollEvent(
        position: tester.getCenter(find.byType(ListView)),
        scrollDelta: Offset(0, dy),
      ));

  testWidgets('a wheel notch glides to its place', (tester) async {
    final list = await pumpList(tester);
    await wheel(tester, 100);
    await tester.pump();
    expect(list.pixels, 0);
    await tester.pump(const Duration(milliseconds: 60));
    expect(list.pixels, inExclusiveRange(0, 100));
    await tester.pumpAndSettle();
    expect(list.pixels, 100);
  });

  testWidgets('quick notches add up', (tester) async {
    final list = await pumpList(tester);
    await wheel(tester, 100);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    await wheel(tester, 100);
    await wheel(tester, 100);
    await tester.pumpAndSettle();
    expect(list.pixels, 300);
  });

  testWidgets('turning the wheel back mid-glide counts from where it was going',
      (tester) async {
    final list = await pumpList(tester);
    await wheel(tester, 200);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    await wheel(tester, -100);
    await tester.pumpAndSettle();
    expect(list.pixels, 100);
  });

  testWidgets('it stops at the end of the list', (tester) async {
    final list = await pumpList(tester);
    await wheel(tester, 99999);
    await tester.pumpAndSettle();
    expect(list.pixels, list.maxScrollExtent);
    await wheel(tester, -99999);
    await tester.pumpAndSettle();
    expect(list.pixels, 0);
  });

  testWidgets('a fine wheel, and reduced motion, move at once', (tester) async {
    var list = await pumpList(tester);
    await wheel(tester, kMinGlideDelta - 1);
    expect(list.pixels, kMinGlideDelta - 1);

    list = await pumpList(tester, still: true);
    final before = list.pixels;
    await wheel(tester, 100);
    expect(list.pixels, before + 100);
  });

  testWidgets('rows take a click while the list glides', (tester) async {
    var taps = 0;
    final list = await pumpList(tester, onTap: () => taps++);
    await wheel(tester, 100);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 40));
    expect(list.activity!.isScrolling, isTrue);
    await tester.tapAt(const Offset(200, 300));
    expect(taps, 1);
    await tester.pumpAndSettle();
  });

  testWidgets('nothing keeps drawing once the glide is over', (tester) async {
    await pumpList(tester);
    await wheel(tester, 100);
    await tester.pumpAndSettle();
    expect(tester.binding.hasScheduledFrame, isFalse);
  });
}
