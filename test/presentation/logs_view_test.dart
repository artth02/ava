import 'package:ava/core/logging/console_log.dart';
import 'package:ava/core/trace/command_trace.dart';
import 'package:ava/data/settings/settings_store.dart';
import 'package:ava/game/domain/entities/keybind.dart';
import 'package:ava/game/domain/lore/lore_reply.dart';
import 'package:ava/l10n/app_localizations.dart';
import 'package:ava/presentation/providers/app_providers.dart';
import 'package:ava/presentation/screens/tactical/command_lane.dart';
import 'package:ava/presentation/screens/tactical/console_log_view.dart';
import 'package:ava/presentation/screens/tactical/details_dialog.dart';
import 'package:ava/presentation/screens/tactical/lore_details.dart';
import 'package:ava/presentation/theme/ava_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Keybind _key(String raw) => Keybind(action: 'x', rawInput: raw, scancodes: const [0x1E]);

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

CommandTrace _withheld() => (TraceRecorder()
      ..add('Speech-to-text', TraceStepStatus.ok)
      ..add('Intent Engine', TraceStepStatus.ok)
      ..add('Keybind Resolver', TraceStepStatus.ok)
      ..skip('Win32 Injection', 'StarCitizen.exe not focused'))
    .finish('not focused');

ConsoleLog _session() => ConsoleLog()
  ..info('whisper-server starting')
  ..transcript('Heard: "ship, turn on lights"')
  ..intent('toggle_lights 0.95')
  ..keybind('Toggle ship lights → L', data: _key('L'))
  ..commandRun('Toggle ship lights', data: (
    trace: _withheld(),
    keybind: _key('L'),
    notPressed: <Keybind>[],
  ))
  ..error('whisper-server stopped')
  ..transcript('No call word, but a game question: "what does the Gladius carry"')
  ..loreReply('what does the Gladius carry', data: _reply);

Future<void> _pump(WidgetTester tester, ConsoleLog log, {bool verbose = false}) async {
  SharedPreferences.setMockInitialValues({'console.verbose': verbose});
  final store = await SettingsStore.open();
  await tester.pumpWidget(ProviderScope(
    overrides: [
      settingsStoreProvider.overrideWithValue(store),
      consoleLogProvider.overrideWithValue(log),
    ],
    child: MaterialApp(
      theme: AvaTheme.build(),
      localizationsDelegates: AppL10n.localizationsDelegates,
      supportedLocales: AppL10n.supportedLocales,
      home: const Scaffold(body: ConsoleLogView()),
    ),
  ));
  await tester.pump();
}

void main() {
  group('groupLogTurns', () {
    test('a command and an answer take the pipeline lines before them', () {
      final turns = groupLogTurns(_session().history);
      final heads = [for (final t in turns) t.head.kind];
      expect(heads, [
        LogKind.info,
        LogKind.commandRun,
        LogKind.error,
        LogKind.loreReply,
      ]);
      expect(turns[1].lines.map((l) => l.kind),
          [LogKind.transcript, LogKind.intent, LogKind.keybind]);
      expect(turns[3].lines.single.kind, LogKind.transcript);
    });

    test('an ignored utterance stands alone, it leads to no turn', () {
      final log = ConsoleLog()..transcript('Ignored — no call word: "hello"');
      final turns = groupLogTurns(log.history);
      expect(turns.single.lines, isEmpty);
    });
  });

  testWidgets('turns on a timeline: a badge, the summary, its status, the time',
      (tester) async {
    await _pump(tester, _session());

    expect(find.text('COMMAND'), findsOneWidget);
    expect(find.text('QUESTION'), findsOneWidget);
    expect(find.textContaining('Toggle ship lights', findRichText: true), findsOneWidget);
    expect(find.textContaining('Not injected', findRichText: true), findsOneWidget);
    expect(find.textContaining('Answered', findRichText: true), findsOneWidget);
    expect(find.text('whisper-server starting'), findsNothing,
        reason: 'operational chatter is verbose only');
    expect(find.text('DETAILS'), findsNWidgets(2));
  });

  testWidgets('a row opens its pipeline lines in place', (tester) async {
    await _pump(tester, _session());
    expect(find.text('toggle_lights 0.95'), findsNothing);

    await tester.tap(find.textContaining('Toggle ship lights', findRichText: true));
    await tester.pumpAndSettle();
    expect(find.text('toggle_lights 0.95'), findsOneWidget);
    expect(find.text('L'), findsOneWidget, reason: 'the matched key as a chip');
  });

  testWidgets('filters keep only commands, questions or errors', (tester) async {
    await _pump(tester, _session());

    await tester.ensureVisible(find.text('Questions'));
    await tester.tap(find.text('Questions'));
    await tester.pump();
    expect(find.text('QUESTION'), findsOneWidget);
    expect(find.text('COMMAND'), findsNothing);

    await tester.ensureVisible(find.text('Errors'));
    await tester.tap(find.text('Errors'));
    await tester.pump();
    expect(find.text('whisper-server stopped'), findsOneWidget);
    expect(find.text('QUESTION'), findsNothing);
  });

  testWidgets('search narrows to what mentions it', (tester) async {
    await _pump(tester, _session());

    await tester.enterText(find.byType(TextField), 'gladius');
    await tester.pump();
    expect(find.text('QUESTION'), findsOneWidget);
    expect(find.text('COMMAND'), findsNothing);
  });

  testWidgets("a command's DETAILS opens the modal with its flow", (tester) async {
    await _pump(tester, _session());

    await tester.tap(find.text('DETAILS').first);
    await tester.pumpAndSettle();
    expect(find.byType(DetailsDialog), findsOneWidget);
    expect(find.byType(TraceFlow), findsOneWidget);
    expect(find.text('NOT INJECTED'), findsOneWidget);
  });

  testWidgets("a question's DETAILS opens the modal with the answer and how",
      (tester) async {
    await _pump(tester, _session());

    await tester.tap(find.text('DETAILS').last);
    await tester.pumpAndSettle();
    expect(find.byType(DetailsDialog), findsOneWidget);
    expect(find.byType(LoreDetails), findsOneWidget);
    expect(find.text(_reply.answer), findsOneWidget);
    expect(find.text(_reply.draft!), findsOneWidget);
    expect(find.text('• ${_reply.usedFacts.first}'), findsOneWidget);
    expect(find.text(_reply.sources.first), findsOneWidget);
  });

  testWidgets('verbose shows the operational lines too', (tester) async {
    await _pump(tester, _session(), verbose: true);
    expect(find.text('whisper-server starting'), findsOneWidget);
  });
}
