import 'package:ava/core/logging/console_log.dart';
import 'package:ava/core/trace/command_trace.dart';
import 'package:ava/data/settings/settings_store.dart';
import 'package:ava/game/domain/entities/keybind.dart';
import 'package:ava/game/domain/lore/lore_reply.dart';
import 'package:ava/l10n/app_localizations.dart';
import 'package:ava/presentation/providers/app_providers.dart';
import 'package:ava/presentation/screens/tactical/console_log_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Keybind _key(String raw) =>
    Keybind(action: 'x', rawInput: raw, scancodes: const [0x1E]);

const _reply = LoreReply(
  answer: 'The Gladius carries two size 3 laser repeaters.',
  draft: 'The Gladius comes with 2 CF-337 Panther Repeaters.',
  usedFacts: ['Gladius: 2x size 3 laser repeater hardpoints'],
  sources: ['game data 4.10.0'],
  languageTag: 'en-US',
  mode: LoreReplyMode.polished,
  outcome: LoreOutcome.answered,
  latency: Duration(milliseconds: 420),
);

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

  testWidgets(
      'DETAILS stays at the right edge, and a long message wraps in the room '
      'that is left', (tester) async {
    tester.view.physicalSize = const Size(900, 600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final log = ConsoleLog()
      ..commandRun('Toggle lights', data: (
        trace: TraceRecorder().finish('Toggle lights'),
        keybind: _key('L'),
        notPressed: const <Keybind>[],
      ))
      ..commandRun(
          'Toggle wings is disabled; StarCitizen.exe not focused; '
          'StarCitizen.exe not focused',
          data: (
            trace: TraceRecorder().finish('long'),
            keybind: null,
            notPressed: [_key('Left Alt + K')],
          ));
    await _pump(tester, log);

    final details = tester.widgetList(find.text('DETAILS')).length;
    expect(details, 2);
    final rights = [
      for (var i = 0; i < 2; i++)
        tester.getTopRight(find.text('DETAILS').at(i)).dx,
    ];
    expect(rights[0], closeTo(rights[1], 0.5),
        reason: 'DETAILS sits at the same x on both rows: $rights');

    // the chord group hugs DETAILS, to its left, not in the middle of the row
    final chord = tester.getTopRight(find.text('Left Alt + K')).dx;
    final detailsLeft = tester.getTopLeft(find.text('DETAILS').at(1)).dx;
    expect(detailsLeft - chord, lessThan(40));
  });

  testWidgets('DETAILS and the chords are centred on the line, not on its top',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 600); // room for one line
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final log = ConsoleLog()
      ..commandRun('Toggle wings is disabled', data: (
        trace: TraceRecorder().finish('x'),
        keybind: null,
        notPressed: [_key('Left Alt + K')],
      ));
    await _pump(tester, log);

    final message = tester.getCenter(find.text('Toggle wings is disabled')).dy;
    final details = tester.getCenter(find.text('DETAILS')).dy;
    // (the chords are centred the same way; their group may wrap in the test
    // font, which is wider than the real one, so only DETAILS is measured)
    expect(details, closeTo(message, 0.5));
  });

  testWidgets('every line starts its message at the same x, whatever the tag',
      (tester) async {
    final log = ConsoleLog()
      ..info('info line')
      ..success('ok line')
      ..warning('warn line')
      ..error('err line')
      ..transcript('stt line')
      ..intent('llm line')
      ..keybind('bind line')
      ..inject('inj line')
      ..commandRun('cmd line')
      ..loreReply('lore line', data: _reply);
    await _pump(tester, log);

    final lefts = {
      for (final m in [
        'info line', 'ok line', 'warn line', 'err line', 'stt line',
        'llm line', 'bind line', 'inj line', 'cmd line', 'lore line',
      ])
        m: tester.getTopLeft(find.text(m)).dx,
    };
    expect(lefts.values.toSet(), hasLength(1), reason: '$lefts');

    // and each tag sits inside its column, brackets included
    for (final tag in ['[INFO]', '[OK]', '[WARN]', '[ERR]', '[STT]', '[LLM]',
        '[BIND]', '[INJ]', '[CMD]', '[LORE]']) {
      expect(find.text(tag), findsOneWidget, reason: tag);
      expect(tester.getTopRight(find.text(tag)).dx,
          lessThanOrEqualTo(lefts.values.first), reason: tag);
    }
  });

  testWidgets('a lore reply shows DETAILS and opens its trace dialog',
      (tester) async {
    final log = ConsoleLog()..loreReply('where do I buy fuel', data: _reply);
    await _pump(tester, log);

    expect(find.text('where do I buy fuel'), findsOneWidget);
    expect(find.text('DETAILS'), findsOneWidget);

    await tester.tap(find.text('DETAILS'));
    await tester.pumpAndSettle();

    expect(find.text('Lore reply'), findsOneWidget);
    expect(find.text(_reply.answer), findsOneWidget);
    expect(find.text('LLM polish'), findsOneWidget);
    // A polished reply shows the draft it was reworded from, right under it.
    expect(find.text('DRAFT BEFORE POLISH'), findsOneWidget);
    expect(find.text(_reply.draft!), findsOneWidget);
    expect(find.text('Answered'), findsOneWidget);
    expect(find.text(_reply.sources.first), findsOneWidget);
    expect(find.text('• ${_reply.usedFacts.first}'), findsOneWidget);
  });
}
