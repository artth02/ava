import 'package:ava/presentation/theme/ava_theme.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('theme + InkWell opt-ins show the hand pointer', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AvaTheme.build(),
      home: Scaffold(
        body: Column(
          children: [
            Switch(key: const Key('switch'), value: true, onChanged: (_) {}),
            OutlinedButton(
                key: const Key('outlined'),
                onPressed: () {},
                child: const Text('a')),
            IconButton(
                key: const Key('icon'),
                onPressed: () {},
                icon: const Icon(Icons.close)),
            SizedBox(
              width: 80,
              height: 40,
              child: InkWell(
                key: const Key('inkwell'),
                mouseCursor: AvaTheme.clickable,
                onTap: () {},
              ),
            ),
          ],
        ),
      ),
    ));

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);

    for (final key in ['switch', 'outlined', 'icon', 'inkwell']) {
      await mouse.moveTo(tester.getCenter(find.byKey(Key(key))));
      await tester.pump();
      expect(
        RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1),
        SystemMouseCursors.click,
        reason: '$key should show the hand pointer',
      );
    }
  });
}
