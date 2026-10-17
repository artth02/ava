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
import 'package:ava/presentation/screens/tactical/tactical_panel.dart';
import 'package:ava/presentation/theme/ava_theme.dart';
import 'package:ava/presentation/widgets/ava_state_logo.dart';
import 'package:ava/game/presentation/screens/hangar/hangar_screen.dart';
import 'package:ava/game/presentation/screens/loadout/loadout_view.dart';
import 'package:ava/presentation/widgets/ava_voice_bars.dart';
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

void main() {
  testWidgets('chat shown: CHAT | LOG tabs over the chat, and the ask field',
      (tester) async {
    await _pump(tester, chatShown: true);

    expect(find.text('CHAT'), findsOneWidget);
    expect(find.text('LOGS'), findsOneWidget);
    expect(find.byType(ChatView), findsOneWidget);
    expect(find.byType(ConsoleLogView), findsNothing);
    expect(find.byType(AskField), findsOneWidget);
    expect(find.byType(LastExchange), findsNothing);
  });

  testWidgets('the LOG tab shows the log stream, and the ask field is on CHAT only',
      (tester) async {
    await _pump(tester, chatShown: true);

    await tester.tap(find.text('LOGS'));
    await tester.pump();

    expect(find.byType(ConsoleLogView), findsOneWidget);
    expect(find.byType(ChatView), findsNothing);
    expect(find.byType(AskField), findsNothing);

    await tester.tap(find.text('CHAT'));
    await tester.pump();
    expect(find.byType(ChatView), findsOneWidget);
    expect(find.byType(AskField), findsOneWidget);
  });

  testWidgets('the HANGAR tab shows the Hangar under the tabs, without the wordmark, bars or chat',
      (tester) async {
    await _pump(tester, chatShown: true);
    expect(find.byType(AvaStateLogo), findsOneWidget);

    await tester.tap(find.text('HANGAR'));
    await tester.pump();
    await tester.pump();

    expect(find.byType(HangarView), findsOneWidget);
    expect(find.text('Ships'), findsOneWidget);
    expect(find.byType(AskField), findsNothing, reason: 'typing belongs to the CHAT tab');
    expect(find.byType(LastExchange), findsNothing, reason: 'the conversation is on the CHAT tab only');
    expect(find.byType(AvaStateLogo), findsNothing);
    expect(find.byType(AvaVoiceBars), findsNothing);

    await tester.tap(find.text('CHAT'));
    await tester.pump();
    expect(find.byType(AvaStateLogo), findsOneWidget);
  });

  testWidgets('the LOADOUT tab: full height like the Hangar, no ask field or chat', (tester) async {
    await _pump(tester, chatShown: true);

    await tester.tap(find.text('LOADOUT'));
    await tester.pump();
    await tester.pump();

    expect(find.byType(LoadoutView), findsOneWidget);
    expect(find.byType(AskField), findsNothing);
    expect(find.byType(LastExchange), findsNothing);
    expect(find.byType(AvaStateLogo), findsNothing);
    expect(find.byType(AvaVoiceBars), findsNothing);
  });

  testWidgets('compact: the latest exchange and the big bars, no field',
      (tester) async {
    await _pump(tester, chatShown: false);

    expect(find.byType(LastExchange), findsOneWidget);
    expect(find.byType(ConversationPanel), findsNothing);
    expect(find.byType(AskField), findsNothing);
  });

  testWidgets('the collapse and expand buttons switch between the two',
      (tester) async {
    await _pump(tester, chatShown: true);

    await tester.tap(find.byTooltip('Compact view'));
    await tester.pump();
    expect(find.byType(LastExchange), findsOneWidget);
    expect(find.byType(AskField), findsNothing);

    await tester.tap(find.byTooltip('Show the chat'));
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

  testWidgets('chat shown: the compact bars sit between the wordmark and the chat',
      (tester) async {
    await _pump(tester, chatShown: true);

    expect(find.byType(AvaVoiceBars), findsOneWidget);
    expect(tester.getTopLeft(find.byType(AvaVoiceBars)).dy,
        lessThan(tester.getTopLeft(find.byType(ConversationPanel)).dy));
    expect(tester.getSize(find.byType(AvaVoiceBars)).height, lessThan(60));
  });

  testWidgets(
      'compact: wide gap wordmark -> exchange, small gap exchange -> bars, '
      'tall bars, the pair sitting low below the wordmark', (tester) async {
    await _pump(tester, chatShown: false);

    expect(find.byType(AvaVoiceBars), findsOneWidget);
    final tagline = tester.getRect(find.text('ADVANCED VOICE ASSISTANT'));
    final exchange = tester.getRect(find.byType(LastExchange));
    final bars = tester.getRect(find.byType(AvaVoiceBars));
    final panel = tester.getRect(find.byType(TacticalPanel));

    final gapTitleToExchange = exchange.top - tagline.bottom;
    final gapExchangeToBars = bars.top - exchange.bottom;
    expect(gapExchangeToBars, inInclusiveRange(0, 16)); // packed together
    expect(gapTitleToExchange, greaterThan(gapExchangeToBars * 6)); // far from the title
    expect(bars.height, greaterThan(150)); // room for the wave to grow

    // The [exchange + bars] pair sits low: more air above it than below, and
    // it stays inside the panel.
    final below = panel.bottom - bars.bottom;
    expect(below, greaterThanOrEqualTo(0));
    expect(gapTitleToExchange, greaterThan(below));
    // Centred horizontally in the panel.
    expect(bars.center.dx, closeTo(panel.center.dx, 1));
  });

  testWidgets('the tagline sits under the wordmark', (tester) async {
    await _pump(tester, chatShown: true);
    expect(find.text('AVA'), findsOneWidget);
    expect(find.text('ADVANCED VOICE ASSISTANT'), findsOneWidget);
    expect(tester.getTopLeft(find.text('ADVANCED VOICE ASSISTANT')).dy,
        greaterThan(tester.getBottomLeft(find.text('AVA')).dy - 1));
  });
}
