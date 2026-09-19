import 'package:ava/presentation/widgets/ava_slider.dart';
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host(
  ValueNotifier<double> v, {
  int? divisions,
  double min = 0,
  double max = 1,
  bool enabled = true,
}) => MaterialApp(
  home: Scaffold(
    body: Center(
      child: SizedBox(
        width: 216, // 200 usable + 2 * 8 thumb radius
        child: ValueListenableBuilder<double>(
          valueListenable: v,
          builder: (_, value, _) => AvaSlider(
            value: value,
            min: min,
            max: max,
            divisions: divisions,
            onChanged: enabled ? (x) => v.value = x : null,
          ),
        ),
      ),
    ),
  ),
);

void main() {
  testWidgets('tap and drag set the value from the pointer position', (
    tester,
  ) async {
    final v = ValueNotifier(0.0);
    await tester.pumpWidget(_host(v));
    final box = tester.getRect(find.byType(AvaSlider));

    await tester.tapAt(Offset(box.left + 8 + 100, box.center.dy));
    expect(v.value, closeTo(0.5, 0.01));

    await tester.dragFrom(
      Offset(box.left + 8 + 100, box.center.dy),
      const Offset(60, 0),
    );
    expect(v.value, closeTo(0.8, 0.02));

    // Dragging past the end clamps.
    await tester.dragFrom(
      Offset(box.left + 8 + 160, box.center.dy),
      const Offset(400, 0),
    );
    expect(v.value, 1.0);
  });

  testWidgets('divisions snap the value', (tester) async {
    final v = ValueNotifier(200.0);
    await tester.pumpWidget(_host(v, divisions: 20, min: 200, max: 1200));
    final box = tester.getRect(find.byType(AvaSlider));

    await tester.tapAt(Offset(box.left + 8 + 100, box.center.dy)); // ~700
    expect(v.value, 700);
  });

  testWidgets('arrow keys step by one division', (tester) async {
    final v = ValueNotifier(0.5);
    await tester.pumpWidget(_host(v, divisions: 10));
    await tester.tap(find.byType(AvaSlider)); // focus it (also sets value)
    final start = v.value;
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pump();
    expect(v.value, closeTo((start + 0.1).clamp(0.0, 1.0), 1e-9));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    expect(v.value, closeTo(start, 1e-9));
  });

  testWidgets('exposes one slider semantics node with increase/decrease', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    final v = ValueNotifier(0.5);
    await tester.pumpWidget(_host(v));

    final node = tester.getSemantics(find.byType(AvaSlider));
    expect(node.flagsCollection.isSlider, isTrue);
    expect(node.value, '50%');
    expect(node.increasedValue, '60%');

    node.owner!.performAction(node.id, SemanticsAction.increase);
    expect(v.value, closeTo(0.6, 1e-9));
    handle.dispose();
  });

  testWidgets('disabled slider ignores input', (tester) async {
    final v = ValueNotifier(0.3);
    await tester.pumpWidget(_host(v, enabled: false));
    final box = tester.getRect(find.byType(AvaSlider));
    await tester.tapAt(Offset(box.right - 20, box.center.dy));
    expect(v.value, 0.3);
  });
}
