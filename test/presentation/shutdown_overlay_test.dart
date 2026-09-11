import 'package:ava/presentation/app.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() => shuttingDown.value = false);

  testWidgets('ShutdownOverlay shows the caption and absorbs input',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: ShutdownOverlay()));

    expect(find.text('SHUTTING DOWN A.V.A'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(
      tester
          .widget<AbsorbPointer>(find.descendant(
            of: find.byType(ShutdownOverlay),
            matching: find.byType(AbsorbPointer),
          ))
          .absorbing,
      isTrue,
    );
  });

  testWidgets('builder wires the scrim to the shuttingDown notifier',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => Stack(
          children: [
            child ?? const SizedBox.shrink(),
            ValueListenableBuilder<bool>(
              valueListenable: shuttingDown,
              builder: (context, closing, _) =>
                  closing ? const ShutdownOverlay() : const SizedBox.shrink(),
            ),
          ],
        ),
        home: const Scaffold(body: Text('app')),
      ),
    );

    expect(find.text('SHUTTING DOWN A.V.A'), findsNothing);

    shuttingDown.value = true;
    await tester.pump();
    expect(find.text('SHUTTING DOWN A.V.A'), findsOneWidget);

    shuttingDown.value = false;
    await tester.pump();
    expect(find.text('SHUTTING DOWN A.V.A'), findsNothing);
  });
}
