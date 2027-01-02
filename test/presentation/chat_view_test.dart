import 'package:ava/core/trace/command_trace.dart';
import 'package:ava/game/domain/entities/keybind.dart';
import 'package:ava/game/domain/lore/lore_entities.dart';
import 'package:ava/game/domain/lore/lore_reply.dart';
import 'package:ava/game/domain/lore/lore_session.dart';
import 'package:ava/game/domain/utterance_outcome.dart';
import 'package:ava/l10n/app_localizations.dart';
import 'package:ava/game/domain/profile/pilot_profile.dart';
import 'package:ava/presentation/widgets/arrival.dart';
import 'package:ava/presentation/providers/chat_providers.dart';
import 'package:ava/presentation/providers/game_data_providers.dart';
import 'package:ava/presentation/providers/lore_providers.dart' show LoreTurnLogEnabled, loreTurnLogEnabledProvider, loreTurnLogProvider;
import 'package:ava/game/domain/lore/lore_turn_log.dart';
import 'package:ava/presentation/providers/profile_providers.dart';
import 'package:ava/presentation/screens/tactical/chat_bubbles.dart';
import 'package:ava/presentation/screens/tactical/chat_view.dart';
import 'package:ava/presentation/screens/tactical/command_lane.dart';
import 'package:ava/presentation/screens/tactical/details_dialog.dart';
import 'package:ava/presentation/screens/tactical/lore_details.dart';
import 'package:ava/presentation/theme/ava_theme.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _Chat extends ChatLog {
  _Chat(this.initial);
  final List<ChatMessage> initial;
  @override
  List<ChatMessage> build() => initial;
}

Widget _host(List<ChatMessage> chat) => ProviderScope(
      overrides: [
        chatLogProvider.overrideWith(() => _Chat(chat)),
        gameDataAvailabilityProvider.overrideWithValue(const LoreOff()),
        loreTurnLogEnabledProvider.overrideWith(_LogOff.new),
      ],
      child: MaterialApp(
        theme: AvaTheme.build(),
        localizationsDelegates: AppL10n.localizationsDelegates,
        supportedLocales: AppL10n.supportedLocales,
        home: const Scaffold(body: ChatView()),
      ),
    );

Widget _bubble(ChatMessage m) => ProviderScope(
      overrides: [loreTurnLogEnabledProvider.overrideWith(_LogOff.new)],
      child: MaterialApp(
        theme: AvaTheme.build(),
        localizationsDelegates: AppL10n.localizationsDelegates,
        supportedLocales: AppL10n.supportedLocales,
        home: Scaffold(body: ChatBubble(message: m)),
      ),
    );

LoreReply _reply(String answer) => LoreReply(
      answer: answer,
      languageTag: 'en-US',
      mode: LoreReplyMode.template,
      outcome: LoreOutcome.answered,
    );

LoreReply _tableReply() => LoreReply(
      answer: 'Gladius vs Arrow: speed 1,193 vs 1,215 m/s.',
      languageTag: 'en-US',
      mode: LoreReplyMode.template,
      outcome: LoreOutcome.answered,
      table: LoreTable(columns: const ['Gladius', 'Arrow'], rows: const [
        LoreTableRow(label: 'Speed', values: ['1,193 m/s', '1,215 m/s'], best: 1),
        LoreTableRow(label: 'Shield', values: ['6,336 HP', null]),
      ]),
    );

CommandFeedback _command({
  CommandFeedbackStatus status = CommandFeedbackStatus.executed,
  String label = 'Flight-ready sequence',
  List<Keybind> keys = const [],
  List<Keybind> notPressed = const [],
  CommandTrace? trace,
}) =>
    CommandFeedback(
      status: status,
      label: label,
      trace: trace ??
          (TraceRecorder()
                ..add('Speech-to-text', TraceStepStatus.ok)
                ..add('Intent Engine', TraceStepStatus.ok)
                ..add('Keybind Resolver', TraceStepStatus.ok)
                ..add('Win32 Injection', TraceStepStatus.ok)
                ..skip('Spoken reply', 'spoken replies off'))
              .finish('Executed'),
      keys: keys,
      notPressed: notPressed,
    );

void main() {
  testWidgets('no messages: an empty chat, no hint', (tester) async {
    await tester.pumpWidget(_host(const []));
    expect(find.text('Ask A.V.A anything, or say a command.'), findsNothing);
    expect(find.byType(ChatBubble), findsNothing);
  });

  testWidgets("a new reply comes after A.V.A's dots; one from before is just there", (tester) async {
    await tester.pumpWidget(_host([
      AvaAnswer(question: 'q', reply: _reply('An old answer.'), at: DateTime.now().subtract(const Duration(minutes: 1))),
      AvaAnswer(question: 'q', reply: _reply('A new answer.')),
    ]));
    expect(find.text('An old answer.'), findsOneWidget, reason: 'at rest: no dots, no slide');
    expect(find.text('A new answer.'), findsNothing);
    expect(find.byType(ThinkingDots), findsOneWidget);

    await tester.pump(kThinkingTime);
    await tester.pumpAndSettle();
    expect(find.byType(ThinkingDots), findsNothing);
    expect(find.text('A new answer.'), findsOneWidget);
    expect(tester.binding.hasScheduledFrame, isFalse, reason: 'arrived: nothing left moving');
  });

  testWidgets("the pilot's balloons sit right, A.V.A's left, newest at the bottom",
      (tester) async {
    await tester.pumpWidget(_host([
      PilotMessage('where can I find tungsten?', via: ChatInput.typed),
      AvaAnswer(
          question: 'where can I find tungsten?',
          reply: _reply('Tungsten is mined by ship in Pyro and Stanton.')),
    ]));
    // A.V.A's reply arrives after her dots.
    await tester.pump(kThinkingTime);
    await tester.pumpAndSettle();

    final pilot = tester.getRect(find.text('where can I find tungsten?'));
    final ava =
        tester.getRect(find.text('Tungsten is mined by ship in Pyro and Stanton.'));
    final view = tester.getRect(find.byType(ChatView));
    expect(pilot.right, greaterThan(view.center.dx));
    expect(ava.left, lessThan(view.center.dx));
    expect(pilot.right, greaterThan(ava.right));
    expect(ava.top, greaterThan(pilot.bottom));
  });

  testWidgets('with the question log on, an answer can be marked "Not right" once, and it is kept',
      (tester) async {
    final log = MemoryLoreTurnLog();
    final answer = AvaAnswer(question: 'where is zorg?', reply: _reply("I don't have that."));
    await log.record(LoreTurnRecord.of(answer.question, answer.reply, at: answer.at));
    await tester.pumpWidget(ProviderScope(
      overrides: [
        loreTurnLogEnabledProvider.overrideWith(_LogOn.new),
        loreTurnLogProvider.overrideWith((ref) async => log),
      ],
      child: MaterialApp(
        theme: AvaTheme.build(),
        localizationsDelegates: AppL10n.localizationsDelegates,
        supportedLocales: AppL10n.supportedLocales,
        home: Scaffold(body: ChatBubble(message: answer)),
      ),
    ));

    await tester.tap(find.text('NOT RIGHT'));
    await tester.pumpAndSettle();

    expect(find.text('NOT RIGHT'), findsNothing);
    expect(find.text('NOTED'), findsOneWidget);
    expect((await log.read()).single.verdict, TurnVerdict.notRight);
  });

  group('a long reply folds behind SEE MORE', () {
    final long = List.generate(
            30, (i) => 'Line $i of a reply that runs on and on about Tiber.')
        .join('\n');

    Future<void> open(WidgetTester tester, String text) async {
      tester.view.physicalSize = const Size(900, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
          _bubble(AvaAnswer(question: 'q', reply: _reply(text))));
    }

    double replyHeight(WidgetTester tester) =>
        tester.getSize(find.byType(CappedReply)).height;

    testWidgets('folded to the cap, with SEE MORE', (tester) async {
      await open(tester, long);
      expect(find.text('SEE MORE'), findsOneWidget);
      expect(find.text('SEE LESS'), findsNothing);
      // The cap, the gap and the link: nowhere near 30 lines (~550 px).
      expect(replyHeight(tester), lessThan(13 * 1.4 * (kReplyCapLines + 2)));
    });

    testWidgets('SEE MORE opens it all, SEE LESS folds it again', (tester) async {
      await open(tester, long);
      final folded = replyHeight(tester);

      await tester.tap(find.text('SEE MORE'));
      await tester.pumpAndSettle();
      expect(find.text('SEE LESS'), findsOneWidget);
      expect(replyHeight(tester), greaterThan(folded * 2));

      await tester.tap(find.text('SEE LESS'));
      await tester.pumpAndSettle();
      expect(find.text('SEE MORE'), findsOneWidget);
      expect(replyHeight(tester), folded);
    });

    testWidgets('a reply that fits has no link', (tester) async {
      await open(tester, List.generate(kReplyCapLines, (i) => 'Line $i').join('\n'));
      expect(find.text('SEE MORE'), findsNothing);
    });

    testWidgets('a line or two past the cap is shown in full, not folded',
        (tester) async {
      await open(tester,
          List.generate(kReplyCapLines + kReplyCapSlackLines, (i) => 'Line $i').join('\n'));
      expect(find.text('SEE MORE'), findsNothing);
    });

    testWidgets("a comparison's table stays under its folded summary",
        (tester) async {
      tester.view.physicalSize = const Size(900, 1400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final reply = LoreReply(
        answer: long,
        languageTag: 'en-US',
        mode: LoreReplyMode.template,
        outcome: LoreOutcome.answered,
        table: _tableReply().table,
      );
      await tester
          .pumpWidget(_bubble(AvaAnswer(question: 'compare', reply: reply)));
      expect(find.text('SEE MORE'), findsOneWidget);
      expect(find.byType(LoreTableView), findsOneWidget);
    });
  });

  testWidgets('with the question log off, an answer has no "Not right"', (tester) async {
    await tester.pumpWidget(_bubble(AvaAnswer(question: 'q?', reply: _reply('Fine.'))));
    expect(find.text('NOT RIGHT'), findsNothing);
  });

  testWidgets("an answer's DETAILS opens how it was answered in the DETAILS modal",
      (tester) async {
    final reply = LoreReply(
      answer: 'In Pyro.',
      languageTag: 'en-US',
      mode: LoreReplyMode.template,
      outcome: LoreOutcome.answered,
      understood: 'about: location · entity: Tungsten (commodity)',
      sources: const ['Strata'],
      stages: [
        const TraceStep(label: 'Candidates', status: TraceStepStatus.ok, detail: '1 found', durationMs: 5),
        const TraceStep(
            label: 'Polish', status: TraceStepStatus.skipped, detail: 'English: the draft is the reply'),
      ],
      latency: const Duration(milliseconds: 12),
    );
    await tester.pumpWidget(_bubble(
        AvaAnswer(question: 'where can I find tungsten?', reply: reply)));

    await tester.tap(find.text('DETAILS'));
    await tester.pumpAndSettle();
    expect(find.byType(DetailsDialog), findsOneWidget);
    expect(find.text('where can I find tungsten?'), findsOneWidget, reason: 'the question heads it');
    expect(find.byType(LoreDetails), findsOneWidget);
    expect(find.text('ANSWERED'), findsOneWidget);
    expect(find.text('TEMPLATE'), findsOneWidget);
    expect(find.textContaining('Tungsten (commodity)', findRichText: true), findsOneWidget);
    expect(find.text('Candidates'), findsOneWidget);
    expect(find.text('5 ms'), findsOneWidget);
    expect(find.text('SKIPPED'), findsOneWidget);
    expect(find.text('TOTAL'), findsOneWidget);
    expect(find.text('12 ms'), findsOneWidget);
    expect(find.text('Strata'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();
    expect(find.byType(DetailsDialog), findsNothing);
  });

  testWidgets('a note says what the pending ask still needs', (tester) async {
    const frame = QuestionFrame(rawText: 'where is iron', kind: QuestionKind.howToGet);
    await tester.pumpWidget(ProviderScope(
      child: _bubble(StillWaitingNote(AwaitingLocation(
        frame: frame,
        context: const LoreContext(frame: frame),
        askedAt: DateTime(2026, 9, 26),
        attempts: 1,
        optional: false,
      ))),
    ));

    expect(find.textContaining('I still need an answer to my question.'),
        findsOneWidget);
    expect(find.textContaining('Waiting for your location'), findsOneWidget);
    expect(find.text('DETAILS'), findsNothing);
  });

  group('command feedback', () {
    testWidgets('label, status, stage dots and a working DETAILS', (tester) async {
      await tester.pumpWidget(_bubble(_command()));

      expect(find.text('Flight-ready sequence'), findsOneWidget);
      expect(find.text('EXECUTED'), findsOneWidget);
      for (final s in ['S', 'I', 'K', 'J', 'R']) {
        expect(find.text(s), findsOneWidget);
      }
      Color dotColor(String letter) =>
          tester.widget<Text>(find.text(letter)).style!.color!;
      expect(dotColor('K'), isNot(dotColor('R'))); // ok (green) vs skipped (yellow)

      await tester.tap(find.text('DETAILS'));
      await tester.pumpAndSettle();
      expect(find.byType(DetailsDialog), findsOneWidget);
      expect(find.byType(TraceFlow), findsOneWidget);
    });

    testWidgets('hovering a stage dot shows what that stage did, in the balloon',
        (tester) async {
      final trace = (TraceRecorder()
            ..add('Keybind Resolver', TraceStepStatus.ok, detail: 'Left Alt + N'))
          .finish('Executed');
      await tester.pumpWidget(_bubble(_command(trace: trace)));
      final dot = tester.getCenter(find.text('K'));

      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(dot);
      await tester.pump();

      expect(find.text('Keybind Resolver: Left Alt + N'), findsOneWidget);
      expect(tester.getCenter(find.text('K')), dot); // the dots don't move

      await mouse.moveTo(Offset.zero);
      await tester.pump();
      expect(find.textContaining('Keybind Resolver'), findsNothing);
    });

    // Tooltips inside the scrolling chat make Windows' accessibility bridge
    // reject semantics updates (flutter/flutter#182444).
    testWidgets('no balloon uses a Tooltip', (tester) async {
      await tester.pumpWidget(_host([
        PilotMessage('ship, gear down', via: ChatInput.voice),
        _command(keys: const [
          Keybind(action: 'v_toggle_landing_system', rawInput: 'N', scancodes: [0x31]),
        ]),
        AvaAnswer(question: 'q', reply: _reply('a')),
        AvaAnswer(question: 'compare', reply: _tableReply()),
        NeedsCallWordNote(),
      ]));
      expect(find.byType(Tooltip), findsNothing);
    });

    testWidgets('a long value wraps: the table never runs past its balloon', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(700, 900);
      addTearDown(tester.view.reset);
      final reply = LoreReply(
        answer: 'Gladius vs MISC Hull C.',
        languageTag: 'en-US',
        mode: LoreReplyMode.template,
        outcome: LoreOutcome.answered,
        table: LoreTable(columns: const ['Gladius', 'MISC Hull C'], rows: const [
          LoreTableRow(label: 'Manufacturer', values: ['Aegis Dynamics', 'Musashi Industrial and Starflight Concern']),
          LoreTableRow(label: 'Speed', values: ['1,193 m/s', '890 m/s'], best: 0),
        ]),
      );
      await tester.pumpWidget(_bubble(AvaAnswer(question: 'compare', reply: reply)));
      expect(tester.takeException(), isNull, reason: 'no overflow');
      final table = tester.getRect(find.byType(LoreTableView));
      expect(table.right, lessThanOrEqualTo(700));
      final name = tester.getRect(find.text('Musashi Industrial and Starflight Concern'));
      expect(name.right, lessThanOrEqualTo(table.right + 0.5));
      expect(name.height, greaterThan(20), reason: 'it wrapped onto a second line');
    });

    testWidgets('a comparison shows its table under the answer, best value lit', (tester) async {
      await tester.pumpWidget(_bubble(AvaAnswer(question: 'compare', reply: _tableReply())));
      expect(find.text('Gladius vs Arrow: speed 1,193 vs 1,215 m/s.'), findsOneWidget);
      expect(find.byType(LoreTableView), findsOneWidget);
      for (final t in ['Gladius', 'Arrow', 'Speed', '1,193 m/s', '1,215 m/s', 'Shield', '—']) {
        expect(find.text(t), findsOneWidget, reason: t);
      }
      final best = tester.widget<Text>(find.text('1,215 m/s'));
      expect(best.style?.color, AvaTheme.accent);
      expect(tester.widget<Text>(find.text('1,193 m/s')).style?.color, AvaTheme.text);
    });

    testWidgets('a withheld injection is a yellow warning, not success',
        (tester) async {
      final trace = (TraceRecorder()
            ..add('Intent Engine', TraceStepStatus.ok)
            ..add('Keybind Resolver', TraceStepStatus.ok)
            ..skip('Win32 Injection', 'StarCitizen.exe not focused'))
          .finish('not focused');
      await tester.pumpWidget(_bubble(
          _command(status: CommandFeedbackStatus.notInjected, trace: trace)));

      expect(find.text('NOT INJECTED'), findsOneWidget);
      expect(find.text('EXECUTED'), findsNothing);
      expect(tester.widget<Text>(find.text('J')).style!.color, AvaTheme.warn);
      expect(tester.widget<Text>(find.text('K')).style!.color, AvaTheme.ok);
    });

    testWidgets("the command's key, split into keycaps; a lone chord is larger",
        (tester) async {
      await tester.pumpWidget(_bubble(_command(keys: const [
        Keybind(action: 'v_atc_request', rawInput: 'Left Alt + N', scancodes: [0x38, 0x31]),
      ])));

      expect(find.text('Left Alt'), findsOneWidget);
      expect(find.text('N'), findsOneWidget);
      expect(find.text('+'), findsOneWidget);
      final lone = tester.widget<Text>(find.text('N')).style!.fontSize!;

      await tester.pumpWidget(_bubble(_command(keys: const [
        Keybind(action: 'v_flight_ready', rawInput: 'Right Alt + R', scancodes: [0x138, 0x13]),
        Keybind(action: 'v_atc_request', rawInput: 'Left Alt + N', scancodes: [0x38, 0x31]),
      ])));
      expect(find.text('Right Alt'), findsOneWidget);
      expect(find.text('Left Alt'), findsOneWidget);
      expect(tester.widget<Text>(find.text('N')).style!.fontSize, lessThan(lone));
    });

    testWidgets('an actionmaps.xml binding shows key names, not raw tokens',
        (tester) async {
      await tester.pumpWidget(_bubble(_command(keys: const [
        Keybind(
          action: 'v_toggle_door_locks',
          rawInput: 'kb1_rctrl+rbracket',
          keyTokens: ['rctrl', 'rbracket'],
          scancodes: [0x11D, 0x1B],
        ),
      ])));

      expect(find.text('Right Ctrl'), findsOneWidget);
      expect(find.text(']'), findsOneWidget);
      expect(find.textContaining('kb1_'), findsNothing);
      expect(find.text('rbracket'), findsNothing);
    });

    testWidgets('a hold binding is tagged HOLD', (tester) async {
      await tester.pumpWidget(_bubble(_command(keys: const [
        Keybind(
          action: 'v_self_destruct',
          rawInput: 'Backspace (Hold)',
          keyTokens: ['backspace'],
          scancodes: [0x0E],
          holdMs: 3000,
        ),
      ])));

      expect(find.text('Backspace'), findsOneWidget);
      expect(find.text('HOLD'), findsOneWidget);
    });

    testWidgets('no keys, no keycaps', (tester) async {
      await tester.pumpWidget(_bubble(_command()));
      expect(find.text('+'), findsNothing);
    });

    testWidgets('a rejected command shows the keys it did not press',
        (tester) async {
      await tester.pumpWidget(_bubble(_command(
        status: CommandFeedbackStatus.failed,
        label: 'Command disabled: Toggle lights',
        notPressed: const [
          Keybind(action: 'v_lights', rawInput: 'L', scancodes: [0x26]),
        ],
      )));

      expect(find.text('NOT RUN'), findsOneWidget);
      expect(find.text('NOT PRESSED'), findsOneWidget);
    });

    testWidgets('an ignored attempt says why in words', (tester) async {
      await tester.pumpWidget(_bubble(CommandFeedback(
        status: CommandFeedbackStatus.ignored,
        label: 'Ignored — no commands enabled',
        trace: TraceRecorder().finish('Ignored'),
        ignored: IgnoreReason.noCommandsEnabled,
      )));

      expect(find.text('IGNORED'), findsOneWidget);
      expect(find.textContaining('No commands are turned on'), findsOneWidget);
      expect(find.textContaining('—'), findsNothing);
    });
  });

  group('learned facts', () {
    Widget host(LearnedFact m, {required bool undone}) => ProviderScope(
          overrides: [
            profileHistoryProvider.overrideWith((ref) => Stream.value([
                  ProfileChange(
                    id: 'c1',
                    source: ChangeSource.voice,
                    summary: 'a Gladius added',
                    at: DateTime(2026, 9, 28),
                    undone: undone,
                  ),
                ])),
          ],
          child: _bubble(m),
        );

    testWidgets('a stored fact offers Undo until it is undone', (tester) async {
      final fact = LearnedFact('Noted: you own a Gladius.', changeId: 'c1');
      await tester.pumpWidget(host(fact, undone: false));
      await tester.pump();
      expect(find.text('Noted: you own a Gladius.'), findsOneWidget);
      expect(find.text('UNDO'), findsOneWidget);
    });

    testWidgets('once undone it says so, and offers nothing', (tester) async {
      await tester.pumpWidget(host(LearnedFact('Noted: you own a Gladius.', changeId: 'c1'),
          undone: true));
      await tester.pump();
      expect(find.text('UNDO'), findsNothing);
      expect(find.text('UNDONE'), findsOneWidget);
    });

    testWidgets('an ask back stores nothing, so has no Undo', (tester) async {
      await tester.pumpWidget(host(LearnedFact('How much? Say it in SCU.'), undone: false));
      await tester.pump();
      expect(find.text('UNDO'), findsNothing);
      expect(find.byType(Tooltip), findsNothing);
    });
  });
}

/// The "Keep a log of questions" switch, off: an answer shows no "Not right".
class _LogOff extends LoreTurnLogEnabled {
  @override
  bool build() => false;
}

class _LogOn extends LoreTurnLogEnabled {
  @override
  bool build() => true;
}
