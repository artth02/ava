import 'package:ava/core/audio/fake_tts_capability_service.dart';
import 'package:ava/core/audio/fake_tts_speaker.dart';
import 'package:ava/core/logging/console_log.dart';
import 'package:ava/data/settings/settings_store.dart';
import 'package:ava/game/domain/lore/lore_reply.dart';
import 'package:ava/l10n/app_localizations.dart';
import 'package:ava/presentation/providers/app_providers.dart';
import 'package:ava/presentation/providers/chat_providers.dart';
import 'package:ava/presentation/providers/voice_providers.dart';
import 'package:ava/presentation/screens/tactical/chat_bubbles.dart';
import 'package:ava/presentation/screens/tactical/reply_control.dart';
import 'package:ava/presentation/theme/ava_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/voice_edges.dart';

LoreReply _reply(String answer) => LoreReply(
      answer: answer,
      languageTag: 'en-US',
      mode: LoreReplyMode.template,
      outcome: LoreOutcome.answered,
    );

AvaAnswer _answer(String text) => AvaAnswer(question: 'q', reply: _reply(text));

final _stop = find.byIcon(Icons.stop_rounded);
final _play = find.byIcon(Icons.play_arrow_rounded);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  /// [messages] as balloons, with a speaker that plays until told otherwise.
  Future<(FakeTtsSpeaker, ProviderContainer)> pump(
    WidgetTester tester,
    List<ChatMessage> messages, {
    bool voiceInstalled = true,
  }) async {
    final speaker = FakeTtsSpeaker(holdPlayback: true);
    final store = await SettingsStore.open();
    final container = ProviderContainer(overrides: [
      ...voiceEdges(
          tts: FakeTtsCapabilityService(kokoroModel: voiceInstalled), speaker: speaker),
      settingsStoreProvider.overrideWithValue(store),
      consoleLogProvider.overrideWithValue(ConsoleLog()),
    ]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: AvaTheme.build(),
        localizationsDelegates: AppL10n.localizationsDelegates,
        supportedLocales: AppL10n.supportedLocales,
        home: Scaffold(
          body: EscapeStopsReply(
            child: Column(
              children: [for (final m in messages) ChatBubble(message: m)],
            ),
          ),
        ),
      ),
    ));
    await tester.pump();
    return (speaker, container);
  }

  /// Lets the player close the mic, speak, and reopen it.
  Future<void> turns(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  testWidgets('Play says the reply again, Stop cuts it off', (tester) async {
    final (speaker, _) = await pump(tester, [_answer('Iron is ~44% here.')]);
    expect(_play, findsOneWidget);
    expect(_stop, findsNothing);

    await tester.tap(_play);
    await turns(tester);
    expect(speaker.spoken.single.text, 'Iron is about 44 percent here.');
    expect(_stop, findsOneWidget);
    expect(_play, findsNothing);
    expect(tester.widget<PlayingBars>(find.byType(PlayingBars)).moving, isTrue);

    await tester.tap(_stop);
    await turns(tester);
    expect(speaker.stopCount, 1);
    expect(_play, findsOneWidget);
    expect(find.byType(PlayingBars), findsNothing);
    expect(tester.binding.hasScheduledFrame, isFalse, reason: 'idle draws nothing');
  });

  testWidgets('a reply played to the end goes back to Play', (tester) async {
    final (speaker, _) = await pump(tester, [_answer('Done.')]);
    await tester.tap(_play);
    await turns(tester);
    speaker.finishPlayback();
    await turns(tester);
    expect(_play, findsOneWidget);
    expect(speaker.stopCount, 0);
  });

  testWidgets('playing another stops the one being said', (tester) async {
    final (speaker, container) =
        await pump(tester, [_answer('First.'), _answer('Second.')]);
    await tester.tap(_play.first);
    await turns(tester);
    await tester.tap(_play); // the second's, the only one left
    await turns(tester);

    expect(speaker.spoken.map((s) => s.text), ['First.', 'Second.']);
    expect(_stop, findsOneWidget);
    expect(_play, findsOneWidget);
    final said = container.read(spokenReplyProvider)!.message! as AvaAnswer;
    expect(said.reply.answer, 'Second.');
    speaker.finishPlayback();
    await turns(tester);
  });

  testWidgets('Esc stops the reply', (tester) async {
    final (speaker, _) = await pump(tester, [_answer('A long answer.')]);
    await tester.tap(_play);
    await turns(tester);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await turns(tester);
    expect(speaker.stopCount, 1);
    expect(_play, findsOneWidget);
  });

  testWidgets('no Play without the reply voice, or with nothing to say', (tester) async {
    await pump(tester, [_answer('Hello.')], voiceInstalled: false);
    expect(_play, findsNothing);
    expect(_stop, findsNothing);
  });

  testWidgets('a note is never said', (tester) async {
    await pump(tester, [NeedsCallWordNote()]);
    expect(_play, findsNothing);
  });
}
