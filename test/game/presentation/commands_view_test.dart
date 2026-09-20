import 'dart:io';

import 'package:ava/game/core/actionmaps_locator.dart';
import 'package:ava/game/domain/intent_catalog.dart';
import 'package:ava/game/presentation/screens/commands_view.dart';
import 'package:ava/presentation/providers/app_providers.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/app_harness.dart';

/// The Commands tab as the player uses it: switch commands on and off, find one,
/// rebind its key, and see where the bindings come from.
void main() {
  final total = kIntentCatalog.length;

  Future<AppHarness> open(
    WidgetTester tester, {
    Map<String, Object> prefs = const {},
    List<ActionmapsFile> discovered = const [],
  }) =>
      AppHarness.pump(tester, const CommandsView(),
          prefs: prefs, discovered: discovered);

  /// The on/off switch on the row of the command called [label].
  Finder switchOf(String label) => find.descendant(
        of: find.ancestor(of: find.text(label), matching: find.byType(Row)).first,
        matching: find.byType(Switch),
      );

  /// The key chip (tappable) on the row of the command called [label].
  Finder keyChipOf(String label) => find.descendant(
        of: find.ancestor(of: find.text(label), matching: find.byType(Row)).first,
        matching: find.byType(InkWell),
      );

  testWidgets('shows every command with its resolved key and status',
      (tester) async {
    await open(tester);

    expect(find.text('Toggle landing gear'), findsOneWidget);
    expect(find.text('0 of $total enabled'), findsOneWidget);
    // Bundled default for the landing gear is N, and it is injectable.
    final row = find.ancestor(
        of: find.text('Toggle landing gear'), matching: find.byType(Row)).first;
    expect(find.descendant(of: row, matching: find.text('N')), findsOneWidget);
    expect(find.descendant(of: row, matching: find.text('INJECTABLE')),
        findsOneWidget);
    expect(find.text('Using bundled defaults'), findsOneWidget);
  });

  testWidgets('switching a command on enables it and updates the count',
      (tester) async {
    final app = await open(tester);

    await tester.tap(switchOf('Toggle landing gear'));
    await tester.pumpAndSettle();

    expect(app.container.read(enabledCommandsProvider), {'toggle_landing_gear'});
    expect(find.text('1 of $total enabled'), findsOneWidget);
    // …and it is remembered by the next run.
    expect((await tester.runAsync(app.reopenSettings))!.enabledCommandIds,
        {'toggle_landing_gear'});
  });

  testWidgets('a category switch turns its whole group on, and off again',
      (tester) async {
    final app = await open(tester);
    final flight =
        kIntentCatalog.where((s) => s.category == 'flight').length;

    // The category header switch is the first Switch of the "FLIGHT" tile.
    final header = find.ancestor(
        of: find.text('FLIGHT'), matching: find.byType(Row)).first;
    final catSwitch = find.descendant(of: header, matching: find.byType(Switch));

    await tester.tap(catSwitch);
    await tester.pumpAndSettle();
    expect(app.container.read(enabledCommandsProvider).length, flight);
    expect(find.text('$flight of $flight enabled'), findsOneWidget);

    await tester.tap(catSwitch);
    await tester.pumpAndSettle();
    expect(app.container.read(enabledCommandsProvider), isEmpty);
  });

  testWidgets('the master switch enables everything and disables it again',
      (tester) async {
    final app = await open(tester);
    // The first Switch on the screen is the auto-detect one; the master switch
    // is the second (next to the "N of M enabled" counter).
    final master = find.byType(Switch).at(1);

    await tester.tap(master);
    await tester.pumpAndSettle();
    expect(app.container.read(enabledCommandsProvider).length, total);
    expect(find.text('$total of $total enabled'), findsOneWidget);

    await tester.tap(master);
    await tester.pumpAndSettle();
    expect(app.container.read(enabledCommandsProvider), isEmpty);
  });

  testWidgets('the filter finds a command by name, by keyword and by key id',
      (tester) async {
    await open(tester);

    Future<void> filter(String q) async {
      await tester.enterText(find.byType(TextField), q);
      await tester.pumpAndSettle();
    }

    await filter('landing');
    expect(find.text('Toggle landing gear'), findsOneWidget);
    expect(find.text('Toggle radar zoom'), findsNothing);

    await filter('chaff'); // a keyword of "launch noise", not in its label
    expect(find.text('Launch noise'), findsOneWidget);
    expect(find.text('Toggle landing gear'), findsNothing);

    await filter('v_toggle_landing_system'); // the CIG binding id
    expect(find.text('Toggle landing gear'), findsOneWidget);

    await filter('zzz-no-such-command');
    expect(find.text('Toggle landing gear'), findsNothing);

    await filter('');
    expect(find.text('Toggle landing gear'), findsOneWidget);
    expect(find.text('Toggle radar zoom'), findsOneWidget);
  });

  group('customizing a key', () {
    Future<void> openDialog(WidgetTester tester) async {
      await tester.tap(keyChipOf('Toggle landing gear'));
      await tester.pumpAndSettle();
      expect(find.text('Customize keybind'), findsOneWidget);
    }

    Future<void> capture(WidgetTester tester, List<LogicalKeyboardKey> keys) async {
      await tester.tap(find.text('N').last); // the capture box shows the current key
      await tester.pump();
      for (final k in keys) {
        await tester.sendKeyDownEvent(k);
      }
      await tester.pump();
    }

    testWidgets('capture a chord, save it: it is used and marked custom',
        (tester) async {
      final app = await open(tester);
      await openDialog(tester);

      await capture(tester, [
        LogicalKeyboardKey.controlRight,
        LogicalKeyboardKey.bracketRight,
      ]);
      expect(find.text('Right Ctrl + ]'), findsOneWidget);

      await tester.tap(find.text('Save'));
      await tester.pumpAndSettle();

      expect(app.container.read(customKeybindsProvider),
          {'v_toggle_landing_system': 'Right Ctrl + ]'});
      await app.settle(tester);
      final keymap = app.container.read(runtimeProvider).requireValue;
      expect(keymap.byAction('v_toggle_landing_system')!.keyTokens,
          ['rctrl', 'rbracket']);
      expect(find.text('CUSTOM'), findsOneWidget);
    });

    testWidgets('Reset removes the custom key and restores the default',
        (tester) async {
      final app = await open(tester, prefs: {
        'keybind.customOverrides': '{"v_toggle_landing_system":"Left Alt + G"}',
      });
      expect(find.text('CUSTOM'), findsOneWidget);

      await tester.tap(keyChipOf('Toggle landing gear'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Reset to default'));
      await tester.pumpAndSettle();

      expect(app.container.read(customKeybindsProvider), isEmpty);
      expect(find.text('CUSTOM'), findsNothing);
    });

    testWidgets('a key that cannot be injected is refused, not saved',
        (tester) async {
      final app = await open(tester);
      await openDialog(tester);

      await capture(tester, [LogicalKeyboardKey.capsLock]);
      expect(find.text('UNRECOGNIZED'), findsOneWidget);

      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(app.container.read(customKeybindsProvider), isEmpty);
    });

    testWidgets(
        'AltGr (Windows sends Left Ctrl just before Right Alt) counts as Right Alt alone',
        (tester) async {
      await open(tester);
      await openDialog(tester);

      await capture(tester, [
        LogicalKeyboardKey.controlLeft,
        LogicalKeyboardKey.altRight,
        LogicalKeyboardKey.keyK,
      ]);
      expect(find.text('Right Alt + K'), findsWidgets);
      expect(find.text('Left Ctrl + Right Alt + K'), findsNothing);
    });
  });

  group('where the bindings come from', () {
    testWidgets('a manually chosen file is named and can be cleared',
        (tester) async {
      final xml = File('${Directory.systemTemp.path}/ava_cmds_${DateTime.now().microsecondsSinceEpoch}.xml')
        ..writeAsStringSync('<ActionMaps><ActionProfiles>'
            '<actionmap name="m"><action name="v_toggle_landing_system">'
            '<rebind input="kb1_lalt+g"/></action></actionmap>'
            '</ActionProfiles></ActionMaps>');
      addTearDown(() => xml.deleteSync());

      final app = await open(tester, prefs: {'keybind.overridePath': xml.path});
      expect(find.textContaining('manual'), findsOneWidget);
      // The player's rebind is what the row now shows.
      final row = find.ancestor(
          of: find.text('Toggle landing gear'), matching: find.byType(Row)).first;
      expect(find.descendant(of: row, matching: find.text('Left Alt + G')),
          findsOneWidget);

      await tester.tap(find.text('CLEAR'));
      await tester.pumpAndSettle();
      expect(app.container.read(keybindOverridePathProvider), isNull);
      expect(find.text('Using bundled defaults'), findsOneWidget);
    });

    testWidgets('a discovered install is shown with its channel', (tester) async {
      final xml = File('${Directory.systemTemp.path}/ava_disc_${DateTime.now().microsecondsSinceEpoch}.xml')
        ..writeAsStringSync('<ActionMaps><ActionProfiles>'
            '<actionmap name="m"><action name="v_toggle_landing_system">'
            '<rebind input="kb1_n"/></action></actionmap>'
            '</ActionProfiles></ActionMaps>');
      addTearDown(() => xml.deleteSync());

      await open(tester, discovered: [
        ActionmapsFile(path: xml.path, channel: 'LIVE', modified: DateTime(2026)),
      ]);
      expect(find.textContaining('LIVE'), findsOneWidget);
      expect(find.text('1 found'), findsOneWidget);
    });

    testWidgets('auto-detect can be switched off, and is remembered',
        (tester) async {
      final app = await open(tester);
      await tester.tap(find.byType(Switch).first);
      await tester.pumpAndSettle();

      expect(app.container.read(keybindAutoDiscoverProvider), isFalse);
      expect((await tester.runAsync(app.reopenSettings))!.keybindAutoDiscover, isFalse);
    });

    testWidgets('rescan asks the locator again', (tester) async {
      var scans = 0;
      final app = await AppHarness.pump(
        tester,
        const CommandsView(),
        scan: () async {
          scans++;
          return const [];
        },
      );
      final before = scans;
      await tester.tap(find.byIcon(Icons.refresh));
      await tester.pumpAndSettle();
      expect(scans, greaterThan(before));
      expect(app.container.read(activeActionmapsPathProvider), isNotNull);
    });
  });
}
