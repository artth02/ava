import 'package:ava/core/logging/console_log.dart';
import 'package:ava/data/settings/settings_store.dart';
import 'package:ava/l10n/app_localizations.dart';
import 'package:ava/presentation/providers/ava_state_provider.dart';
import 'package:ava/presentation/providers/app_providers.dart';
import 'package:ava/presentation/providers/chat_providers.dart';
import 'package:ava/presentation/providers/hangar_providers.dart';
import 'package:ava/presentation/providers/listening_providers.dart';
import 'package:ava/presentation/screens/tactical/ask_field.dart';
import 'package:ava/presentation/screens/tactical/chat_bubbles.dart';
import 'package:ava/presentation/screens/tactical/chat_view.dart';
import 'package:ava/presentation/screens/tactical/console_log_view.dart';
import 'package:ava/presentation/screens/tactical/reply_toast.dart';
import 'package:ava/presentation/screens/tactical/section_dock.dart';
import 'package:ava/presentation/screens/tactical/tactical_panel.dart';
import 'package:ava/presentation/theme/ava_theme.dart';
import 'package:ava/presentation/widgets/ava_state_logo.dart';
import 'package:ava/game/presentation/screens/hangar/hangar_screen.dart';
import 'package:ava/game/presentation/screens/loadout/loadout_view.dart';
import 'package:ava/presentation/widgets/ava_voice_bars.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/test_voice_listener.dart';

class _LogPanel extends LogPanelVisible {
  _LogPanel(this.initial);
  final bool initial;
  @override
  bool build() => initial;

  @override
  Future<void> set(bool on) async => state = on; // no store in this test
}

class _Chat extends ChatLog {
  _Chat(this.initial);
  final List<ChatMessage> initial;
  @override
  List<ChatMessage> build() => initial;
}

Future<void> _pump(WidgetTester tester,
    {required bool chatShown, List<ChatMessage> chat = const []}) async {
  SharedPreferences.setMockInitialValues({});
  final store = await SettingsStore.open();
  await tester.pumpWidget(ProviderScope(
    overrides: [
      settingsStoreProvider.overrideWithValue(store),
      consoleLogProvider.overrideWithValue(ConsoleLog()),
      avaVisualStateProvider.overrideWithValue(AvaVisualState.idle),
      voiceListenerProvider.overrideWithValue(TestVoiceListener()),
      logPanelVisibleProvider.overrideWith(() => _LogPanel(chatShown)),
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

Future<void> _open(WidgetTester tester, String section) async {
  await tester.tap(
      find.descendant(of: find.byType(SectionDock), matching: find.text(section)));
  await tester.pump();
  await tester.pump();
}

double _labelOpacity(WidgetTester tester, String label) => tester
    .widget<AnimatedOpacity>(find.ancestor(
        of: find.descendant(of: find.byType(SectionDock), matching: find.text(label)),
        matching: find.byType(AnimatedOpacity)))
    .opacity;

final _bigBars =find.byWidgetPredicate((w) => w is AvaVoiceBars && w.fill);
final _orbBars = find.descendant(
    of: find.byType(SectionDock), matching: find.byType(AvaVoiceBars));

void main() {
  testWidgets('opens on the Assistant: wordmark, chat and ask field over the dock',
      (tester) async {
    await _pump(tester, chatShown: true);

    for (final label in ['HANGAR', 'LOADOUT', 'ASSISTANT', 'LOGS']) {
      expect(find.descendant(of: find.byType(SectionDock), matching: find.text(label)),
          findsOneWidget, reason: label);
    }
    final xs = [for (final l in ['ASSISTANT', 'HANGAR', 'LOADOUT', 'LOGS'])
      tester.getCenter(find.descendant(of: find.byType(SectionDock), matching: find.text(l))).dx];
    expect(xs, orderedEquals([...xs]..sort()), reason: 'Assistant first, then Hangar, Loadout, Logs');
    expect(_labelOpacity(tester, 'ASSISTANT'), 1, reason: 'the open section is named');
    expect(_labelOpacity(tester, 'HANGAR'), 0, reason: 'the others are bare icons');
    expect(find.byType(AvaStateLogo), findsOneWidget);
    expect(find.byType(ChatView), findsOneWidget);
    expect(find.byType(AskField), findsOneWidget);
    expect(find.byType(LastExchange), findsNothing);
    expect(find.text('CHAT'), findsNothing, reason: 'the chat is the Assistant now');
    expect(tester.getTopLeft(find.byType(SectionDock)).dy,
        greaterThan(tester.getBottomLeft(find.byType(AskField)).dy),
        reason: 'the dock is the page foot');
  });

  testWidgets('a hovered section shows as a circle with its name, the open one stays',
      (tester) async {
    await _pump(tester, chatShown: true);

    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(tester.getCenter(find.descendant(
        of: find.byType(SectionDock), matching: find.byIcon(Icons.terminal_rounded))));
    await tester.pumpAndSettle();
    expect(_labelOpacity(tester, 'LOGS'), 1);
    expect(_labelOpacity(tester, 'ASSISTANT'), 1);
    expect(find.byType(ConsoleLogView), findsNothing, reason: 'hovering opens nothing');

    await mouse.moveTo(Offset.zero);
    await tester.pumpAndSettle();
    expect(_labelOpacity(tester, 'LOGS'), 0);
  });

  testWidgets('LOGS shows the log stream full height, without the wordmark or ask field',
      (tester) async {
    await _pump(tester, chatShown: true);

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
    await _pump(tester, chatShown: true);

    await _open(tester, 'HANGAR');
    expect(find.byType(HangarView), findsOneWidget);
    expect(find.text('Ships'), findsOneWidget);
    expect(find.byType(AskField), findsNothing, reason: 'typing belongs to the Assistant');
    expect(find.byType(AvaStateLogo), findsNothing);
    expect(find.byType(AvaVoiceBars), findsOneWidget);
    expect(_orbBars, findsOneWidget);
  });

  testWidgets('LOADOUT: full height like the Hangar, no ask field or chat', (tester) async {
    await _pump(tester, chatShown: true);

    await _open(tester, 'LOADOUT');
    expect(find.byType(LoadoutView), findsOneWidget);
    expect(find.byType(AskField), findsNothing);
    expect(find.byType(LastExchange), findsNothing);
    expect(find.byType(AvaStateLogo), findsNothing);
  });

  testWidgets("A.V.A's reply surfaces over another section, then goes", (tester) async {
    await _pump(tester, chatShown: true);
    await _open(tester, 'HANGAR');
    expect(find.byType(ChatBubble), findsNothing);

    final container =
        ProviderScope.containerOf(tester.element(find.byType(TacticalPanel)));
    container.read(chatLogProvider.notifier).add(PilotMessage('typed', via: ChatInput.typed));
    await tester.pump();
    expect(find.byType(ChatBubble), findsNothing, reason: "the pilot's own words don't pop up");

    container.read(chatLogProvider.notifier).add(LoreUnavailableNote());
    await tester.pump();
    expect(find.descendant(of: find.byType(ReplyToast), matching: find.byType(NoteBubble)),
        findsOneWidget);

    await tester.pump(kReplyToastTime);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byType(ChatBubble), findsNothing);
  });

  testWidgets('a tap on the reply opens the Assistant', (tester) async {
    await _pump(tester, chatShown: true);
    await _open(tester, 'LOADOUT');

    final container =
        ProviderScope.containerOf(tester.element(find.byType(TacticalPanel)));
    container.read(chatLogProvider.notifier).add(LoreUnavailableNote());
    await tester.pump();
    await tester.tap(find.byType(ReplyToast));
    await tester.pump();

    expect(find.byType(ChatView), findsOneWidget);
    expect(find.byType(ReplyToast), findsNothing);
  });

  testWidgets('compact: the latest exchange and the big bars, no field',
      (tester) async {
    await _pump(tester, chatShown: false);

    expect(find.byType(LastExchange), findsOneWidget);
    expect(find.byType(ChatView), findsNothing);
    expect(find.byType(AskField), findsNothing);
    expect(_bigBars, findsOneWidget);
  });

  testWidgets('the collapse and expand buttons switch between the two',
      (tester) async {
    await _pump(tester, chatShown: true);

    await tester.tap(find.byTooltip('Compact view'));
    await tester.pump();
    expect(find.byType(LastExchange), findsOneWidget);
    expect(find.byType(AskField), findsNothing);

    await tester.tap(find.byTooltip('Show the conversation'));
    await tester.pump();
    expect(find.byType(ChatView), findsOneWidget);
    expect(find.byType(AskField), findsOneWidget);
  });

  testWidgets('compact shows what the pilot last said and the replies after it',
      (tester) async {
    await _pump(tester, chatShown: false, chat: [
      PilotMessage('first question', via: ChatInput.typed),
      NeedsCallWordNote(),
      PilotMessage('second question', via: ChatInput.voice),
      LoreUnavailableNote(),
    ]);

    expect(find.text('"second question"'), findsOneWidget);
    expect(find.textContaining('first question'), findsNothing);
    expect(find.byType(NoteBubble), findsOneWidget);
    expect(find.textContaining("can't answer questions"), findsOneWidget);
  });

  testWidgets('conversation: the only voice bars are the dock orb\'s',
      (tester) async {
    await _pump(tester, chatShown: true);

    expect(find.byType(AvaVoiceBars), findsOneWidget);
    expect(_orbBars, findsOneWidget);
  });

  testWidgets(
      'compact: wide gap wordmark -> exchange, small gap exchange -> bars, '
      'tall bars, the pair sitting low below the wordmark', (tester) async {
    await _pump(tester, chatShown: false);

    final tagline = tester.getRect(find.text('ADVANCED VOICE ASSISTANT'));
    final exchange = tester.getRect(find.byType(LastExchange));
    final bars = tester.getRect(_bigBars);
    final section = tester.getRect(find.byType(AssistantSection));

    final gapTitleToExchange = exchange.top - tagline.bottom;
    final gapExchangeToBars = bars.top - exchange.bottom;
    expect(gapExchangeToBars, inInclusiveRange(0, 16)); // packed together
    expect(gapTitleToExchange, greaterThan(gapExchangeToBars * 6)); // far from the title
    expect(bars.height, greaterThan(150)); // room for the wave to grow

    // The [exchange + bars] pair sits low: more air above it than below, and
    // it stays inside the section.
    final below = section.bottom - bars.bottom;
    expect(below, greaterThanOrEqualTo(0));
    expect(gapTitleToExchange, greaterThan(below));
    // Centred horizontally in the section.
    expect(bars.center.dx, closeTo(section.center.dx, 1));
  });

  testWidgets('the tagline sits under the wordmark', (tester) async {
    await _pump(tester, chatShown: true);
    expect(find.text('AVA'), findsOneWidget);
    expect(find.text('ADVANCED VOICE ASSISTANT'), findsOneWidget);
    expect(tester.getTopLeft(find.text('ADVANCED VOICE ASSISTANT')).dy,
        greaterThan(tester.getBottomLeft(find.text('AVA')).dy - 1));
  });
}
