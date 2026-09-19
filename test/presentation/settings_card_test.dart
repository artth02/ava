import 'package:ava/presentation/theme/ava_theme.dart';
import 'package:ava/presentation/widgets/settings_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _host(Widget child) => MaterialApp(
      theme: AvaTheme.build(),
      home: Scaffold(body: SingleChildScrollView(child: child)),
    );

void main() {
  testWidgets('a card shows its uppercase label, action and children',
      (tester) async {
    await tester.pumpWidget(_host(const SettingsCard(
      label: 'Voice input',
      action: Icon(Icons.refresh),
      children: [Text('one'), Text('two')],
    )));

    expect(find.text('VOICE INPUT'), findsOneWidget);
    expect(find.byIcon(Icons.refresh), findsOneWidget);
    expect(find.text('one'), findsOneWidget);
    expect(find.text('two'), findsOneWidget);
    expect(find.byType(Divider), findsNothing);
  });

  testWidgets('a divided card puts a hairline between rows only',
      (tester) async {
    await tester.pumpWidget(_host(const SettingsCard(
      label: 'Interaction',
      divided: true,
      children: [Text('a'), Text('b'), Text('c')],
    )));
    expect(find.byType(Divider), findsNWidgets(2));
  });

  testWidgets('inputs inside a card use the lighter field fill',
      (tester) async {
    await tester.pumpWidget(_host(const SettingsCard(
      label: 'x',
      children: [TextField(key: Key('field'))],
    )));
    final inCard = Theme.of(tester.element(find.byKey(const Key('field'))));
    expect(inCard.inputDecorationTheme.fillColor, AvaTheme.fieldOnCard);
  });

  testWidgets('a toggle row shows its texts and flips on tap', (tester) async {
    bool? changed;
    await tester.pumpWidget(_host(SettingsToggleRow(
      title: 'Spoken replies',
      subtitle: 'A.V.A speaks',
      value: false,
      onChanged: (v) => changed = v,
    )));
    expect(find.text('Spoken replies'), findsOneWidget);
    expect(find.text('A.V.A speaks'), findsOneWidget);

    await tester.tap(find.text('Spoken replies')); // the whole row toggles
    expect(changed, isTrue);
  });

  testWidgets('a dropdown shows the selected item and reports changes',
      (tester) async {
    String? picked;
    await tester.pumpWidget(_host(SettingsCard(
      label: 'x',
      children: [
        SettingsDropdown<String>(
          value: 'b',
          items: const [
            DropdownMenuItem(value: 'a', child: Text('Alpha')),
            DropdownMenuItem(value: 'b', child: Text('Beta')),
          ],
          onChanged: (v) => picked = v,
        ),
      ],
    )));
    expect(find.text('Beta'), findsOneWidget);

    await tester.tap(find.text('Beta'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Alpha').last);
    await tester.pumpAndSettle();
    expect(picked, 'a');
  });
}
