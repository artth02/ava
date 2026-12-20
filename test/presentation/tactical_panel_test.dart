import 'package:ava/core/logging/console_log.dart';
import 'package:ava/core/trace/command_trace.dart';
import 'package:ava/data/settings/settings_store.dart';
import 'package:ava/l10n/app_localizations.dart';
import 'package:ava/presentation/providers/ava_state_provider.dart';
import 'package:ava/presentation/providers/app_providers.dart';
import 'package:ava/presentation/providers/chat_providers.dart';
import 'package:ava/presentation/providers/game_data_providers.dart';
import 'package:ava/presentation/providers/hangar_providers.dart';
import 'package:ava/presentation/providers/listening_providers.dart';
import 'package:ava/presentation/providers/voice_providers.dart';
import 'package:ava/presentation/screens/tactical/ask_field.dart';
import 'package:ava/presentation/screens/tactical/chat_bubbles.dart';
import 'package:ava/presentation/screens/tactical/chat_view.dart';
import 'package:ava/presentation/screens/tactical/command_lane.dart';
import 'package:ava/presentation/screens/tactical/console_log_view.dart';
import 'package:ava/presentation/screens/tactical/reply_toast.dart';
import 'package:ava/presentation/screens/tactical/section_dock.dart';
import 'package:ava/presentation/screens/tactical/tactical_panel.dart';
import 'package:ava/presentation/theme/ava_theme.dart';
import 'package:ava/presentation/widgets/ava_state_logo.dart';
import 'package:ava/game/presentation/screens/hangar/hangar_screen.dart';
import 'package:ava/game/presentation/screens/loadout/loadout_view.dart';
import 'package:ava/presentation/widgets/ava_voice_bars.dart';
import 'package:ava/presentation/widgets/smooth_scroll.dart';
import 'package:ava/presentation/widgets/arrival.dart';
import 'package:ava/game/domain/lore/lore_reply.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/test_voice_listener.dart';


class _Chat extends ChatLog {
  _Chat(this.initial);
  final List<ChatMessage> initial;
  @override
  List<ChatMessage> build() => initial;
}

Future<void> _pump(WidgetTester tester,
    {List<ChatMessage> chat = const []}) async {
  SharedPreferences.setMockInitialValues({});
  final store = await SettingsStore.open();
  await tester.pumpWidget(ProviderScope(
    overrides: [
      settingsStoreProvider.overrideWithValue(store),
      consoleLogProvider.overrideWithValue(ConsoleLog()),
      avaVisualStateProvider.overrideWithValue(AvaVisualState.idle),
      voiceListenerProvider.overrideWithValue(TestVoiceListener()),
      chatLogProvider.overrideWith(() => _Chat(chat)),
      // No corpus: the Hangar says so rather than reach for the disk.
      hangarCatalogProvider.overrideWith((ref) async => null),
    ],
    child: MaterialApp(
      theme: AvaTheme.build(),
      localizationsDelegates: AppL10n.localizationsDelegates,
      supportedLocales: AppL10n.supportedLocales,
      home: const Scaffold(body: TacticalPanel()),
    ),
  ));
  await tester.pump();
}

Finder _circle(String section) =>
    find.byKey(ValueKey('dock-${section.toLowerCase()}'));

Future<void> _open(WidgetTester tester, String section) async {
  await tester.tap(_circle(section));
  await tester.pumpAndSettle();
}

double _labelOpacity(WidgetTester tester, String label) => tester
    .widget<AnimatedOpacity>(find
        .ancestor(
            of: find.descendant(of: find.byType(SectionDock), matching: find.text(label)),
            matching: find.byType(AnimatedOpacity))
        .first)
    .opacity;

final _orbBars = find.descendant(
    of: find.byType(SectionDock), matching: find.byType(AvaVoiceBars));

void main() {
  testWidgets('opens on the Assistant: wordmark, chat and ask field over the dock',
      (tester) async {
    await _pump(tester);

    for (final label in ['HANGAR', 'LIVE', 'LOADOUT', 'ASSISTANT', 'LOGS']) {
      expect(find.descendant(of: find.byType(SectionDock), matching: find.text(label)),
          findsOneWidget, reason: label);
    }
    final dock = tester.getRect(find.byType(SectionDock));
    final open = tester.getRect(_circle('ASSISTANT'));
    expect(open.center.dx, closeTo(dock.center.dx, 1), reason: 'the open section is in the middle');
    expect(open.width, greaterThan(tester.getSize(_circle('HANGAR')).width),
        reason: 'and the biggest');
    expect(tester.getCenter(_circle('LIVE')).dx, greaterThan(open.center.dx),
        reason: 'the next section sits on its right');
    final xs = [for (final s in ['LOGS', 'HANGAR', 'ASSISTANT', 'LIVE', 'LOADOUT']) tester.getCenter(_circle(s)).dx];
    expect(xs, orderedEquals([...xs]..sort()), reason: 'the order wraps round, the open one in the middle');
    expect(_labelOpacity(tester, 'ASSISTANT'), 0, reason: 'the open one is never named');
    expect(_labelOpacity(tester, 'HANGAR'), 0, reason: 'nor the others, until hovered');
    expect(find.byType(AvaStateLogo), findsOneWidget);
    expect(find.byType(ChatView), findsOneWidget);
    expect(find.byType(AskField), findsOneWidget);
    expect(find.text('CHAT'), findsNothing, reason: 'the chat is the Assistant now');
    expect(tester.getTopLeft(find.byType(SectionDock)).dy,
        greaterThan(tester.getBottomLeft(find.byType(AskField)).dy),
        reason: 'the dock is the page foot');
  });

  testWidgets('a hovered section shows as a circle with its name, the open one stays',
      (tester) async {
    await _pump(tester);

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(_circle('LOGS')));
    await tester.pumpAndSettle();
    expect(_labelOpacity(tester, 'LOGS'), 1);
    expect(_labelOpacity(tester, 'ASSISTANT'), 0);
    expect(find.byType(ConsoleLogView), findsNothing, reason: 'hovering opens nothing');

    await mouse.moveTo(Offset.zero);
    await tester.pumpAndSettle();
    expect(_labelOpacity(tester, 'LOGS'), 0);
  });

  testWidgets('wide: the command lane beside a centred timeline chat; narrow: no lane',
      (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(1600, 900);
    addTearDown(tester.view.reset);
    await _pump(tester);

    expect(find.byType(CommandLane), findsOneWidget);
    // The conversation itself: the scrollbar's room beside it doesn't count.
    final view = tester.getRect(find.byType(ChatView));
    final chat = Rect.fromLTRB(
        view.left, view.top, view.right - kScrollbarGutter, view.bottom);
    final panel = tester.getRect(find.byType(TacticalPanel));
    expect(chat.width, lessThanOrEqualTo(920), reason: 'a readable width, not the screen');
    expect(chat.center.dx, closeTo(panel.center.dx, 1), reason: 'centred');
    expect(tester.getRect(find.byType(CommandLane)).right, lessThan(chat.left));
    expect(tester.getRect(find.byType(AskField)).center.dx, closeTo(panel.center.dx, 1));

    // In between, the chat sits beside the lane, but the ask field stays
    // centred over the dock.
    tester.view.physicalSize = const Size(1000, 900);
    await tester.pump();
    expect(find.byType(CommandLane), findsOneWidget);
    final beside = tester.getRect(find.byType(ChatView));
    final mid = tester.getRect(find.byType(TacticalPanel));
    expect(beside.center.dx, greaterThan(mid.center.dx + 50), reason: 'the chat is off to the right');
    expect(tester.getRect(find.byType(AskField)).center.dx, closeTo(mid.center.dx, 1),
        reason: 'the field is not');

    tester.view.physicalSize = const Size(700, 900);
    await tester.pump();
    expect(find.byType(CommandLane), findsNothing,
        reason: 'too narrow: commands go back into the chat');
  });

  testWidgets('a click brings that section to the middle, the rest shift along',
      (tester) async {
    await _pump(tester);
    final middle = tester.getCenter(find.byType(SectionDock)).dx;

    await _open(tester, 'LOADOUT');
    expect(tester.getCenter(_circle('LOADOUT')).dx, closeTo(middle, 1));
    expect(tester.getCenter(_circle('LOGS')).dx, greaterThan(middle));
    expect(tester.getCenter(_circle('ASSISTANT')).dx, lessThan(tester.getCenter(_circle('LIVE')).dx));
    expect(tester.getCenter(_circle('LIVE')).dx, lessThan(middle));
    expect(tester.getCenter(_circle('HANGAR')).dx, greaterThan(tester.getCenter(_circle('LOGS')).dx),
        reason: 'the order wraps round: two on each side of the open circle');
    expect(tester.getSize(_circle('ASSISTANT')).width,
        lessThan(tester.getSize(_circle('LOADOUT')).width));
  });

  testWidgets('LOGS shows the log stream full height, without the wordmark or ask field',
      (tester) async {
    await _pump(tester);

    await _open(tester, 'LOGS');
    expect(find.byType(ConsoleLogView), findsOneWidget);
    expect(find.byType(ChatView), findsNothing);
    expect(find.byType(AskField), findsNothing);
    expect(find.byType(AvaStateLogo), findsNothing);

    await _open(tester, 'ASSISTANT');
    expect(find.byType(ChatView), findsOneWidget);
    expect(find.byType(AskField), findsOneWidget);
    expect(find.byType(AvaStateLogo), findsOneWidget);
  });

  testWidgets('HANGAR: the Hangar full height; the voice bars stay in the dock',
      (tester) async {
    await _pump(tester);

    await _open(tester, 'HANGAR');
    expect(find.byType(HangarView), findsOneWidget);
    expect(find.text('Ships'), findsOneWidget);
    expect(find.byType(AskField), findsNothing, reason: 'typing belongs to the Assistant');
    expect(find.byType(AvaStateLogo), findsNothing);
    expect(find.byType(AvaVoiceBars), findsOneWidget);
    expect(_orbBars, findsOneWidget);
  });

  testWidgets('LOADOUT: full height like the Hangar, no ask field or chat', (tester) async {
    await _pump(tester);

    await _open(tester, 'LOADOUT');
    expect(find.byType(LoadoutView), findsOneWidget);
    expect(find.byType(AskField), findsNothing);
    expect(find.byType(AvaStateLogo), findsNothing);
  });

  testWidgets("A.V.A's reply surfaces over another section, then goes", (tester) async {
    await _pump(tester);
    await _open(tester, 'HANGAR');
    expect(find.byType(ChatBubble), findsNothing);

    final container =
        ProviderScope.containerOf(tester.element(find.byType(TacticalPanel)));
    container.read(chatLogProvider.notifier).add(PilotMessage('typed', via: ChatInput.typed));
    await tester.pump();
    expect(find.byType(ChatBubble), findsNothing, reason: "the pilot's own words don't pop up");

    container.read(chatLogProvider.notifier).add(LoreUnavailableNote(const GameDataMissing()));
    await tester.pump();
    expect(
        find.descendant(
            of: find.byType(ReplyToast),
            matching: find.text("I don't have the game data yet, so I can't answer questions.")),
        findsOneWidget,
        reason: 'one short line over the dock');

    await tester.pump(kReplyToastTime);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(ChatBubble), findsNothing);
  });

  testWidgets("an answer's first sentence over the dock, after A.V.A's dots", (tester) async {
    await _pump(tester);
    await _open(tester, 'HANGAR');
    final container = ProviderScope.containerOf(tester.element(find.byType(TacticalPanel)));
    container.read(chatLogProvider.notifier).add(AvaAnswer(
        question: 'where is iron?',
        reply: const LoreReply(
            answer: 'Iron is mined by ship in Stanton. Richest: Adir in Pyro.',
            languageTag: 'en-US',
            mode: LoreReplyMode.template,
            outcome: LoreOutcome.answered)));
    await tester.pump();
    expect(find.descendant(of: find.byType(ReplyToast), matching: find.byType(ThinkingDots)), findsOneWidget);

    await tester.pump(kThinkingTime);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.descendant(of: find.byType(ReplyToast), matching: find.byType(ThinkingDots)), findsNothing);
    expect(find.text('Iron is mined by ship in Stanton.'), findsOneWidget, reason: 'the first sentence only');
    await tester.pump(kReplyToastTime);
    await tester.pumpAndSettle();
  });

  testWidgets('the reply over the dock stays, with Stop, while it is being said',
      (tester) async {
    await _pump(tester);
    await _open(tester, 'HANGAR');
    final container = ProviderScope.containerOf(tester.element(find.byType(TacticalPanel)));
    final answer = AvaAnswer(
        question: 'where is iron?',
        reply: const LoreReply(
            answer: 'Iron is mined by ship in Stanton.',
            languageTag: 'en-US',
            mode: LoreReplyMode.template,
            outcome: LoreOutcome.answered));
    container.read(chatLogProvider.notifier).add(answer);
    container.read(spokenReplyProvider.notifier).state = (message: answer, sounding: true);
    final stop = find.descendant(
        of: find.byType(ReplyToast), matching: find.byIcon(Icons.stop_rounded));

    await tester.pump();
    await tester.pump(kThinkingTime);
    await tester.pump(kReplyToastTime);
    await tester.pump(const Duration(milliseconds: 400));
    expect(stop, findsOneWidget, reason: 'its time is up, but it is still being said');

    container.read(spokenReplyProvider.notifier).state = null; // said to the end
    await tester.pump();
    expect(stop, findsNothing);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text('Iron is mined by ship in Stanton.'), findsNothing);
  });

  testWidgets('a tap on the reply opens the Assistant', (tester) async {
    await _pump(tester);
    await _open(tester, 'LOADOUT');

    final container =
        ProviderScope.containerOf(tester.element(find.byType(TacticalPanel)));
    container.read(chatLogProvider.notifier).add(LoreUnavailableNote(const GameDataMissing()));
    await tester.pump();
    await tester.tap(find.byType(ReplyToast));
    await tester.pump();

    expect(find.byType(ChatView), findsOneWidget);
    expect(find.byType(ReplyToast), findsNothing);
  });

  testWidgets('conversation: the only voice bars are the dock orb\'s',
      (tester) async {
    await _pump(tester);

    expect(find.byType(AvaVoiceBars), findsOneWidget);
    expect(_orbBars, findsOneWidget);
  });

  testWidgets('the tagline sits under the wordmark', (tester) async {
    await _pump(tester);
    expect(find.text('AVA'), findsOneWidget);
    expect(find.text('ADVANCED VOICE ASSISTANT'), findsOneWidget);
    expect(tester.getTopLeft(find.text('ADVANCED VOICE ASSISTANT')).dy,
        greaterThan(tester.getBottomLeft(find.text('AVA')).dy - 1));
  });

  testWidgets('the scrollbars sit beside the balloons and the cards, and the '
      'balloons line up with the ask field', (tester) async {
    tester.view.physicalSize = const Size(1800, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final at = DateTime(2026, 1, 1, 12);
    await _pump(tester, chat: [
      for (var i = 0; i < 30; i++) ...[
        PilotMessage('question $i', via: ChatInput.typed, at: at),
        CommandFeedback(
            status: CommandFeedbackStatus.executed,
            label: 'Landing gear',
            trace: TraceRecorder().finish('Executed'),
            at: at),
      ],
    ]);

    Rect list(Type inside) => tester.getRect(
        find.descendant(of: find.byType(inside), matching: find.byType(ListView)));
    final balloon = tester.getRect(find.byType(ChatBubble).first);
    expect(balloon.right, closeTo(tester.getRect(find.byType(AskField)).right, 0.5));
    // A desktop scrollbar takes the list's last 10 px.
    expect(list(ChatView).right - balloon.right, greaterThanOrEqualTo(12));
    final card = tester.getRect(find.byType(CommandStripCard).first);
    expect(list(CommandLane).right - card.right, greaterThanOrEqualTo(12));
  });
}
