import 'package:ava/presentation/theme/ava_theme.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Only buttons ripple: an ink fill under anything else ignores the rounded
/// shape drawn over it and flashes as a square.
void main() {
  /// A filled shape that can be seen: a ripple or a press tint.
  final visibleInk = paints
    ..something((method, arguments) =>
        const {#drawCircle, #drawRect, #drawRRect, #drawPath}.contains(method) &&
        (arguments.last as Paint).color.a > 0);

  /// [child] held down by touch (so no hover tint is in the way), long enough for any press effect to show.
  Future<RenderObject> hold(WidgetTester tester, Widget child) async {
    await tester.pumpWidget(MaterialApp(
      theme: AvaTheme.build(),
      home: Scaffold(body: Center(child: child)),
    ));
    final at = tester.getCenter(find.byWidget(child));
    final finger = await tester.startGesture(at);
    addTearDown(finger.up);
    await tester.pump(kPressTimeout + const Duration(milliseconds: 20));
    await tester.pump(const Duration(milliseconds: 150));
    return Material.of(tester.element(find.descendant(
            of: find.byWidget(child), matching: find.byType(Text))))
        as RenderObject;
  }

  for (final (name, child) in <(String, Widget)>[
    ('a row', InkWell(onTap: () {}, child: const Text('tap'))),
    ('a list tile', ListTile(onTap: () {}, title: const Text('tap'))),
    ('a chip', ChoiceChip(selected: false, onSelected: (_) {}, label: const Text('tap'))),
  ]) {
    testWidgets('$name draws no ripple when pressed', (tester) async {
      expect(await hold(tester, child), isNot(visibleInk));
    });
  }

  for (final (name, child) in <(String, Widget)>[
    ('text', TextButton(onPressed: () {}, child: const Text('tap'))),
    ('outlined', OutlinedButton(onPressed: () {}, child: const Text('tap'))),
    ('filled', FilledButton(onPressed: () {}, child: const Text('tap'))),
  ]) {
    testWidgets('a $name button still ripples', (tester) async {
      expect(await hold(tester, child), visibleInk);
    });
  }
}
