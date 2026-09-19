import 'package:ava/core/logging/console_log.dart';
import 'package:ava/core/trace/command_trace.dart';
import 'package:ava/data/settings/settings_store.dart';
import 'package:ava/game/domain/entities/keybind.dart';
import 'package:ava/l10n/app_localizations.dart';
import 'package:ava/presentation/providers/app_providers.dart';
import 'package:ava/presentation/screens/tactical/console_log_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Keybind _key(String raw) =>
    Keybind(action: 'x', rawInput: raw, scancodes: const [0x1E]);

Future<void> _pump(WidgetTester tester, ConsoleLog log) async {
  SharedPreferences.setMockInitialValues({});
  final store = await SettingsStore.open();
  await tester.pumpWidget(ProviderScope(
    overrides: [
      settingsStoreProvider.overrideWithValue(store),
      consoleLogProvider.overrideWithValue(log),
    ],
    child: const MaterialApp(
      localizationsDelegates: AppL10n.localizationsDelegates,
      supportedLocales: AppL10n.supportedLocales,
      home: Scaffold(body: ConsoleLogView()),
    ),
  ));
  await tester.pump();
}

void main() {
  testWidgets('a not-run command shows "not pressed" and its dimmed chords',
      (tester) async {
    final log = ConsoleLog()
      ..commandRun('Prep for takeoff is disabled', data: (
        trace: TraceRecorder().finish('Prep for takeoff is disabled'),
        keybind: null,
        notPressed: [_key('Right Alt + R'), _key('Left Alt + N')],
      ));
    await _pump(tester, log);

    expect(find.text('Prep for takeoff is disabled'), findsOneWidget);
    expect(find.text('NOT PRESSED'), findsOneWidget);
    expect(find.text('Right Alt + R'), findsOneWidget);
    expect(find.text('Left Alt + N'), findsOneWidget);
    expect(find.text('DETAILS'), findsOneWidget);
  });

  testWidgets('an executed command line has no not-pressed chips',
      (tester) async {
    final log = ConsoleLog()
      ..commandRun('Toggle lights', data: (
        trace: TraceRecorder().finish('Toggle lights'),
        keybind: _key('L'),
        notPressed: const <Keybind>[],
      ));
    await _pump(tester, log);

    expect(find.text('Toggle lights'), findsOneWidget);
    expect(find.text('NOT PRESSED'), findsNothing);
    expect(find.text('DETAILS'), findsOneWidget);
  });
}
