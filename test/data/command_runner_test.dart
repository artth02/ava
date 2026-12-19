import 'package:ava/core/audio/fake_microphone_service.dart';
import 'package:ava/core/audio/fake_tts_speaker.dart';
import 'package:ava/core/logging/console_log.dart';
import 'package:ava/core/platform/focus_guard_fake.dart';
import 'package:ava/core/platform/input_injector_fake.dart';
import 'package:ava/game/data/db/database.dart';
import 'package:ava/game/data/db/universe_db_locator.dart' show CorpusState;
import 'package:ava/game/data/intent/fake_intent_parser.dart';
import 'package:ava/game/data/keybind/default_keymap_repository.dart';
import 'package:ava/data/settings/settings_store.dart';
import 'package:ava/game/domain/lore/lore_reply.dart';
import 'package:ava/game/domain/usecases/execute_voice_command.dart';
import 'package:ava/game/domain/utterance_outcome.dart';
import 'package:ava/core/trace/command_trace.dart';
import 'package:ava/game/domain/lore/lore_session.dart';
import 'package:ava/presentation/providers/app_providers.dart';
import 'package:ava/presentation/providers/chat_providers.dart';
import 'package:ava/presentation/providers/game_data_providers.dart';
import 'package:ava/presentation/providers/audio_providers.dart';
import 'package:ava/presentation/providers/lore_providers.dart';
import 'package:ava/presentation/providers/profile_providers.dart';
import 'package:ava/game/data/profile/pilot_database.dart';
import 'package:ava/presentation/providers/voice_providers.dart';
import 'package:drift/drift.dart' hide isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/pipeline_overrides.dart';

Future<ProviderContainer> _boot(
  FakeInputInjector injector,
  ConsoleLog log, {
  bool gameFocused = true,
  UniverseDatabase? loreDb,
  LoreSession? session,
}) async {
  SharedPreferences.setMockInitialValues({});
  final store = await SettingsStore.open();
  final keybinds = DefaultKeymapRepository(
    assetKey: 'assets/game/defaults/star_citizen_keybinds.json',
    fromAsset: false,
  );
  await keybinds.load();

  final c = ProviderContainer(
    overrides: [
      settingsStoreProvider.overrideWithValue(store),
      consoleLogProvider.overrideWithValue(log),
      microphoneServiceProvider.overrideWithValue(FakeMicrophoneService()),
      inputInjectorProvider.overrideWithValue(injector),
      ttsSpeakerProvider
          .overrideWith((ref) => FakeTtsSpeaker()),
      testShipLexiconOverride,
      gameFocused
          ? testFocusGuardOverride
          : focusGuardProvider
              .overrideWithValue(FakeFocusGuard(allow: false)),
      runtimeProvider.overrideWith((ref) async => keybinds),
      intentParserProvider.overrideWith((ref) async => const FakeIntentParser()),
      // Would otherwise touch path_provider (getApplicationSupportDirectory)
      // unmocked in this file; a real in-memory corpus opts in via [loreDb].
      universeDbProvider.overrideWith((ref) async => loreDb),
      corpusStateProvider.overrideWith(
          (ref) async => loreDb == null ? CorpusState.missing : CorpusState.ready),
      textEmbedderProvider.overrideWith((ref) async => null),
      // The LLM path probes disk through path_provider too; none of these
      // tests exercise it, so keep lore in template mode.
      llmFilesInstalledProvider.overrideWith((ref) async => false),
      if (session != null) loreSessionProvider.overrideWithValue(session),
      // The pilot profile lives in memory here, never under app-support.
      pilotDbProvider.overrideWith((ref) async {
        final db = PilotDatabase(NativeDatabase.memory());
        ref.onDispose(db.close);
        return db;
      }),
    ],
  );
  await c.read(runtimeProvider.future);
  await c.read(intentParserProvider.future);
  return c;
}

/// A minimal in-memory corpus: one ambiguous family (two sizes) so a
/// disambiguation round-trip is exercisable end to end through the runner.
Future<UniverseDatabase> _seedLoreDb() async {
  final db = UniverseDatabase(NativeDatabase.memory());
  const family = 'KLWE:WeaponGun:LaserRepeater';
  for (final size in [1, 3]) {
    await db.into(db.items).insert(ItemsCompanion.insert(
          id: 'klwe_laserrepeater_s$size',
          name: 'Repeater S$size',
          nameNorm: 'repeater s$size',
          family: family,
          kind: ItemKind.weaponGun.name,
          type: 'LaserRepeater',
          size: Value(size),
          description: 'A size $size laser repeater.',
        ));
  }
  // A ship and an ore the pilot can tell A.V.A about.
  await db.into(db.ships).insert(ShipsCompanion.insert(
      id: 'AEGS_Gladius',
      name: 'Gladius',
      nameNorm: 'gladius',
      role: 'Light Fighter',
      description: '',
      hardpointSummary: ''));
  await db.into(db.commodities).insert(CommoditiesCompanion.insert(
      id: 'Quantanium', name: 'Quantainium', nameNorm: 'quantainium', kind: 'mineral'));
  // Iron on more moons than an answer names: the reply offers the closest.
  await db.into(db.commodities).insert(
      CommoditiesCompanion.insert(id: 'Iron', name: 'Iron', nameNorm: 'iron', kind: 'mineral'));
  for (final (id, name, kind, parent) in [
    ('STANTON', 'Stanton', 'system', null),
    ('strata_hur', 'Hurston', 'planet', 'STANTON'),
    ('starmap_lorville', 'Lorville', 'landingzone', 'strata_hur'),
    for (final moon in ['Magda', 'Arial', 'Ita', 'Aberdeen', 'Daymar', 'Yela'])
      ('strata_${moon.toLowerCase()}', moon, 'moon', moon == 'Magda' ? 'strata_hur' : 'STANTON'),
  ]) {
    await db.into(db.locations).insert(LocationsCompanion.insert(
        id: id, name: name, nameNorm: name.toLowerCase(), kind: kind, parentId: Value(parent)));
  }
  for (final moon in ['Magda', 'Arial', 'Ita', 'Aberdeen', 'Daymar', 'Yela']) {
    await db.into(db.mineableSites).insert(MineableSitesCompanion.insert(
        commodityId: 'Iron',
        locationId: 'strata_${moon.toLowerCase()}',
        method: 'ship', yieldPercent: const Value(20.0), note: 'Ship mining, ~20.0% relative yield.'));
  }
  return db;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('commandRunnerProvider.run executes the pipeline end to end', () async {
    final injector = FakeInputInjector();
    final log = ConsoleLog();
    final c = await _boot(injector, log);
    addTearDown(c.dispose);
    await enableAllCommands(c);
    expect(c.read(executeVoiceCommandProvider), isA<ExecuteVoiceCommand>());

    final fired =
        await c.read(commandRunnerProvider.notifier).run('ship, raise the landing gear');

    expect(fired, isTrue);
    final outcome = c.read(commandRunnerProvider).value as CommandRan?;
    expect(outcome?.result.outcome, CommandOutcome.executed);
    expect(injector.events, ['+31', '-31']);
    final logText = log.history.map((e) => e.message).join('\n');
    expect(logText, contains('Executed: Toggle landing gear'));
    final feedback = c.read(chatLogProvider).last as CommandFeedback;
    expect(feedback.status, CommandFeedbackStatus.executed);
    expect(feedback.label, 'Toggle landing gear');
    // The balloon shows the key that was pressed.
    expect(feedback.keys.map((k) => k.rawInput), ['N']);
  });

  test('game not focused: nothing injected, but the chat records a warning',
      () async {
    final injector = FakeInputInjector();
    final c = await _boot(injector, ConsoleLog(), gameFocused: false);
    addTearDown(c.dispose);
    await enableAllCommands(c);

    final fired = await c
        .read(commandRunnerProvider.notifier)
        .run('ship, raise the landing gear');

    expect(fired, isFalse);
    expect(injector.events, isEmpty);
    final last = c.read(chatLogProvider).last as CommandFeedback;
    expect(last.status, CommandFeedbackStatus.notInjected);
    expect(last.label, 'Toggle landing gear');
    // Withheld, but the balloon still shows which key it would have pressed.
    expect(last.keys.map((k) => k.rawInput), ['N']);
  });

  group('chat', () {
    // A trace from the voice listener marks the text as spoken.
    Future<bool> say(ProviderContainer c, String text) =>
        c.read(commandRunnerProvider.notifier).run(text, trace: TraceRecorder());

    test('a spoken command: the pilot\'s words, then what ran', () async {
      final c = await _boot(FakeInputInjector(), ConsoleLog());
      addTearDown(c.dispose);
      await enableAllCommands(c);

      await say(c, 'ship, raise the landing gear');

      final chat = c.read(chatLogProvider);
      expect(chat, hasLength(2));
      final said = chat.first as PilotMessage;
      expect(said.text, 'ship, raise the landing gear');
      expect(said.via, ChatInput.voice);
      expect((chat.last as CommandFeedback).status, CommandFeedbackStatus.executed);
    });

    test('speech with no call word never reaches the chat', () async {
      final c = await _boot(FakeInputInjector(), ConsoleLog());
      addTearDown(c.dispose);
      await enableAllCommands(c);

      await say(c, 'raise the landing gear');

      expect(c.read(chatLogProvider), isEmpty);
    });

    test('an utterance heard twice is one balloon with one reply', () async {
      final c = await _boot(FakeInputInjector(), ConsoleLog());
      addTearDown(c.dispose);
      await enableAllCommands(c);

      await say(c, 'ship, raise the landing gear');
      await say(c, 'ship, raise the landing gear');

      final chat = c.read(chatLogProvider);
      expect(chat.whereType<PilotMessage>(), hasLength(1));
      expect(chat.whereType<CommandFeedback>(), hasLength(1));
    });

    test('a disabled command is a failed attempt with the keys not pressed',
        () async {
      final c = await _boot(FakeInputInjector(), ConsoleLog());
      addTearDown(c.dispose);
      await c.read(enabledCommandsProvider.notifier).toggle('toggle_landing_gear', true);

      await say(c, 'ship, toggle the lights');

      final feedback = c.read(chatLogProvider).last as CommandFeedback;
      expect(feedback.status, CommandFeedbackStatus.failed);
      expect(feedback.keys, isEmpty);
      expect(feedback.notPressed, isNotEmpty);
    });

    test('no commands enabled: A.V.A says why nothing ran', () async {
      final c = await _boot(FakeInputInjector(), ConsoleLog());
      addTearDown(c.dispose);

      await say(c, 'ship, raise the landing gear');

      final feedback = c.read(chatLogProvider).last as CommandFeedback;
      expect(feedback.status, CommandFeedbackStatus.ignored);
      expect(feedback.ignored, IgnoreReason.noCommandsEnabled);
    });

    test('a typed question shows at once, then the answer; an ask that '
        'isn\'t answered says what it still needs', () async {
      final c = await _boot(FakeInputInjector(), ConsoleLog(), loreDb: await _seedLoreDb());
      addTearDown(c.dispose);
      final runner = c.read(commandRunnerProvider.notifier);

      final asking = runner.ask('where do i buy a laser repeater');
      final sent = c.read(chatLogProvider).single as PilotMessage;
      expect(sent.via, ChatInput.typed);
      await asking;

      final answer = c.read(chatLogProvider).last as AvaAnswer;
      expect(answer.question, 'where do i buy a laser repeater');
      expect(answer.reply.outcome, LoreOutcome.asked);

      await runner.ask('banana');
      final note = c.read(chatLogProvider).last as StillWaitingNote;
      expect(note.pending, isA<AwaitingSlot>());
    });

    test('typed with no call word while lore is off: a note, not silence',
        () async {
      final c = await _boot(FakeInputInjector(), ConsoleLog());
      addTearDown(c.dispose);
      await enableAllCommands(c);
      await c.read(loreEnabledProvider.notifier).set(false);

      await c.read(commandRunnerProvider.notifier).ask('raise the landing gear');

      final chat = c.read(chatLogProvider);
      expect(chat.first, isA<PilotMessage>());
      expect(chat.last, isA<NeedsCallWordNote>());
    });

    group('spoken with no call word', () {
      test('a game question is answered, and shows in the chat', () async {
        final injector = FakeInputInjector();
        final log = ConsoleLog();
        final c = await _boot(injector, log, loreDb: await _seedLoreDb());
        addTearDown(c.dispose);
        await enableAllCommands(c);

        final fired = await say(c, 'where is iron located?');

        expect(fired, isFalse);
        expect(injector.events, isEmpty);
        final chat = c.read(chatLogProvider);
        expect((chat.first as PilotMessage).via, ChatInput.voice);
        expect((chat.last as AvaAnswer).reply.answer, contains('Iron'));
        expect(log.history.map((e) => e.message).join('\n'),
            contains('No call word, but a game question'));
      });

      test('a list question is game vocabulary: answered, and "more" pages on', () async {
        final injector = FakeInputInjector();
        final c = await _boot(injector, ConsoleLog(), loreDb: await _seedLoreDb());
        addTearDown(c.dispose);
        await enableAllCommands(c);

        await say(c, 'what moons are there?');
        final first = (c.read(chatLogProvider).last as AvaAnswer).reply.answer;
        expect(first, contains('6 moons'));
        expect(first, contains('and 1 more'));

        await say(c, 'more');
        final second = (c.read(chatLogProvider).last as AvaAnswer).reply.answer;
        expect(second, startsWith('6-6 of 6:'));
        expect(injector.events, isEmpty);
      });

      test('a command, chatter, or a question about nothing in the game is ignored',
          () async {
        final injector = FakeInputInjector();
        final c = await _boot(injector, ConsoleLog(), loreDb: await _seedLoreDb());
        addTearDown(c.dispose);
        await enableAllCommands(c);

        await say(c, 'raise the landing gear');
        await say(c, 'what are you doing tonight?');
        expect(c.read(chatLogProvider), isEmpty);

        // Even mid-conversation, a command needs the call word.
        await say(c, 'where is iron located?');
        final before = c.read(chatLogProvider).length;
        await say(c, 'toggle the lights');
        expect(c.read(chatLogProvider), hasLength(before));
        expect(injector.events, isEmpty);
      });

      test('in a conversation, where the pilot is and a follow-up need no call word',
          () async {
        final c = await _boot(FakeInputInjector(), ConsoleLog(), loreDb: await _seedLoreDb());
        addTearDown(c.dispose);

        await say(c, 'where is iron located?');
        await say(c, "I'm at Lorville");
        final located = c.read(chatLogProvider).last as AvaAnswer;
        expect(located.reply.answer, contains('Closest to Lorville: Magda near Hurston'));

        await say(c, 'where can I find it?');
        final followUp = c.read(chatLogProvider).last as AvaAnswer;
        expect(followUp.question, 'where can I find it?');
        expect(followUp.reply.understood, contains('carried: Iron'));
      });

      test('in a conversation: thanks gets a line back, chatter with nothing to say stays out, '
          '"that\'s all" closes it', () async {
        final injector = FakeInputInjector();
        final c = await _boot(injector, ConsoleLog(), loreDb: await _seedLoreDb());
        addTearDown(c.dispose);
        await enableAllCommands(c);

        await say(c, 'where is iron located?');
        await say(c, 'thanks');
        expect((c.read(chatLogProvider).last as AvaAnswer).reply.answer,
            anyOf("You're welcome.", 'Anytime.', 'Happy to help.'));

        final before = c.read(chatLogProvider).length;
        await say(c, 'what are you doing tonight?');
        expect(c.read(chatLogProvider), hasLength(before), reason: 'a question about nothing: quiet');

        await say(c, "that's all");
        final closed = c.read(chatLogProvider).length;
        await say(c, 'where can I find it?');
        expect(c.read(chatLogProvider), hasLength(closed), reason: 'the conversation is over');
        expect(injector.events, isEmpty);
      });

      test('a follow-up after the conversation went quiet is ignored', () async {
        var now = DateTime(2026, 9, 26, 12);
        final c = await _boot(FakeInputInjector(), ConsoleLog(),
            loreDb: await _seedLoreDb(), session: LoreSession(now: () => now));
        addTearDown(c.dispose);

        await say(c, 'where is iron located?');
        final before = c.read(chatLogProvider).length;
        now = now.add(kUnaddressedWindow + const Duration(seconds: 1));
        await say(c, 'where can I find it?');

        expect(c.read(chatLogProvider), hasLength(before));
      });

      test('a pending "which size?" takes a size, never chatter', () async {
        final c = await _boot(FakeInputInjector(), ConsoleLog(), loreDb: await _seedLoreDb());
        addTearDown(c.dispose);
        final session = c.read(loreSessionProvider);

        await say(c, 'where do i buy a laser repeater?');
        expect(session.state, isA<AwaitingSlot>());

        await say(c, "ok let's go");
        expect(session.state, isA<AwaitingSlot>());
        expect(c.read(chatLogProvider).last, isA<AvaAnswer>()); // no new balloon

        await say(c, 'size three');
        final answer = c.read(chatLogProvider).last as AvaAnswer;
        expect(answer.reply.answer, contains('Repeater S3'));
      });

      test('lore off: nothing is answered without the call word', () async {
        final c = await _boot(FakeInputInjector(), ConsoleLog(), loreDb: await _seedLoreDb());
        addTearDown(c.dispose);
        await c.read(loreEnabledProvider.notifier).set(false);

        await say(c, 'where is iron located?');

        expect(c.read(chatLogProvider), isEmpty);
      });
    });

    test('a question with no universe data installed: a note', () async {
      final c = await _boot(FakeInputInjector(), ConsoleLog());
      addTearDown(c.dispose);
      await c.read(corpusStateProvider.future); // the overridden database skips it

      await c
          .read(commandRunnerProvider.notifier)
          .runLore('where do i buy a laser repeater');

      expect(
          c.read(chatLogProvider).last,
          isA<LoreUnavailableNote>()
              .having((n) => n.cause, 'cause', isA<GameDataMissing>()));
    });
  });

  test('a disabled command logs the keys it would have pressed', () async {
    final injector = FakeInputInjector();
    final log = ConsoleLog();
    final c = await _boot(injector, log);
    addTearDown(c.dispose);
    // Something must be enabled, else the runner skips before parsing.
    await c.read(enabledCommandsProvider.notifier).toggle('toggle_landing_gear', true);

    final fired = await c
        .read(commandRunnerProvider.notifier)
        .run('ship, toggle the lights');

    expect(fired, isFalse);
    expect(injector.events, isEmpty);
    final data = log.history.lastWhere((e) => e.kind == LogKind.commandRun).data
        as CommandRunLogData;
    expect(data.notPressed, isNotEmpty);
    expect(data.notPressed.single.rawInput, isNotEmpty);
  });

  test('an executed command logs no would-press keys', () async {
    final log = ConsoleLog();
    final c = await _boot(FakeInputInjector(), log);
    addTearDown(c.dispose);
    await enableAllCommands(c);

    await c.read(commandRunnerProvider.notifier).run('ship, raise the landing gear');

    final data = log.history.lastWhere((e) => e.kind == LogKind.commandRun).data
        as CommandRunLogData;
    expect(data.notPressed, isEmpty);
  });

  test('a transcript without a ship name is ignored', () async {
    final injector = FakeInputInjector();
    final c = await _boot(injector, ConsoleLog());
    addTearDown(c.dispose);
    await enableAllCommands(c);

    final fired =
        await c.read(commandRunnerProvider.notifier).run('raise the landing gear');

    expect(fired, isFalse);
    expect(injector.events, isEmpty);
  });

  test('with no commands enabled, an addressed command is skipped fast', () async {
    final injector = FakeInputInjector();
    final log = ConsoleLog();
    final c = await _boot(injector, log);
    addTearDown(c.dispose);
    // enabledCommandsProvider defaults to empty — do NOT enable anything.

    final fired = await c
        .read(commandRunnerProvider.notifier)
        .run('ship, raise the landing gear');

    expect(fired, isFalse);
    expect(injector.events, isEmpty);
    expect(log.history.map((e) => e.message).join('\n'),
        contains('no commands enabled'));
  });

  test('overlapping run() calls serialize — injections never interleave',
      () async {
    final injector = FakeInputInjector();
    final c = await _boot(injector, ConsoleLog());
    addTearDown(c.dispose);
    await enableAllCommands(c);

    final n = c.read(commandRunnerProvider.notifier);
    await Future.wait([
      n.run('ship, raise the landing gear'),
      n.run('ship, toggle the lights'),
    ]);

    // Two complete press/release pairs, in order, never A+ B+ A- B-.
    expect(injector.events.length, 4);
    expect(injector.events[0].startsWith('+'), isTrue);
    expect(injector.events[1].startsWith('-'), isTrue);
    expect(injector.events[2].startsWith('+'), isTrue);
    expect(injector.events[3].startsWith('-'), isTrue);
  });

  test('the same action inside the dedupe window fires once', () async {
    final injector = FakeInputInjector();
    final log = ConsoleLog();
    final c = await _boot(injector, log);
    addTearDown(c.dispose);
    await enableAllCommands(c);

    final n = c.read(commandRunnerProvider.notifier);
    final first = await n.run('ship, raise the landing gear');
    final second = await n.run('ship, raise the landing gear');

    expect(first, isTrue);
    expect(second, isFalse);
    expect(injector.events, ['+31', '-31']); // one press/release only
    expect(log.history.map((e) => e.message).join('\n'), contains('Duplicate'));
  });

  group('lore', () {
    test('a question with lore on routes to lore and updates the transcript',
        () async {
      final c = await _boot(FakeInputInjector(), ConsoleLog(), loreDb: await _seedLoreDb());
      addTearDown(c.dispose);
      await enableAllCommands(c);

      final fired = await c
          .read(commandRunnerProvider.notifier)
          .run('ship, where do i buy a laser repeater');

      expect(fired, isFalse);
      final outcome = c.read(commandRunnerProvider).value;
      expect(outcome, isA<LoreReplied>());
      expect((outcome as LoreReplied).reply.outcome, LoreOutcome.asked);
      expect(c.read(loreSessionProvider).history, hasLength(1));
    });

    test('lore off keeps the old command-only behaviour for a question',
        () async {
      final c = await _boot(FakeInputInjector(), ConsoleLog());
      addTearDown(c.dispose);
      await enableAllCommands(c);
      await c.read(loreEnabledProvider.notifier).set(false);

      final fired = await c
          .read(commandRunnerProvider.notifier)
          .run('ship, where do i buy a laser repeater');

      expect(fired, isFalse);
      final outcome = c.read(commandRunnerProvider).value;
      expect(outcome, isA<CommandRan>());
      expect((outcome as CommandRan).result.outcome, CommandOutcome.parseFailed);
    });

    test('no commands enabled: a question still routes to lore', () async {
      final c = await _boot(FakeInputInjector(), ConsoleLog(), loreDb: await _seedLoreDb());
      addTearDown(c.dispose);
      // enabledCommandsProvider defaults to empty — do NOT enable anything.

      final fired = await c
          .read(commandRunnerProvider.notifier)
          .run('ship, where do i buy a laser repeater');

      expect(fired, isFalse);
      expect(c.read(commandRunnerProvider).value, isA<LoreReplied>());
    });

    test('a pending clarification captures "size three"', () async {
      final c = await _boot(FakeInputInjector(), ConsoleLog(), loreDb: await _seedLoreDb());
      addTearDown(c.dispose);
      await enableAllCommands(c);

      await c
          .read(commandRunnerProvider.notifier)
          .run('ship, where do i buy a laser repeater');
      expect(c.read(loreSessionProvider).isPending, isTrue);

      await c.read(commandRunnerProvider.notifier).run('ship, size three');

      final outcome = c.read(commandRunnerProvider).value as LoreReplied;
      expect(outcome.reply.outcome, LoreOutcome.answered);
      expect(outcome.reply.answer, contains('Repeater S3'));
      expect(c.read(loreSessionProvider).isPending, isFalse);
    });

    test('a "closest spots" offer takes a place, and never swallows a command', () async {
      final injector = FakeInputInjector();
      final c = await _boot(injector, ConsoleLog(), loreDb: await _seedLoreDb());
      addTearDown(c.dispose);
      await enableAllCommands(c);
      final runner = c.read(commandRunnerProvider.notifier);
      final session = c.read(loreSessionProvider);

      await runner.run('ship, where is iron located');
      final offered = c.read(commandRunnerProvider).value as LoreReplied;
      expect(offered.reply.followUp, contains('Tell me where you are'));
      expect(session.hasOffer, isTrue);

      // A command goes through; the offer is dropped.
      expect(await runner.run('ship, raise the landing gear'), isTrue);
      expect(injector.events, isNotEmpty);
      expect(session.isPending, isFalse);

      // Offered again, a place answers it — and is remembered.
      await runner.run('ship, where can I mine iron');
      await runner.run("ship, I'm at Lorville");
      final answered = c.read(commandRunnerProvider).value as LoreReplied;
      expect(answered.reply.answer, contains('Closest to Lorville: Magda near Hurston'));
      expect(session.pilotLocation?.name, 'Lorville');
    });

    test('"I\'m at Lorville" with nothing pending is noted, not run as a command', () async {
      final injector = FakeInputInjector();
      final c = await _boot(injector, ConsoleLog(), loreDb: await _seedLoreDb());
      addTearDown(c.dispose);
      await enableAllCommands(c);

      await c.read(commandRunnerProvider.notifier).run("ship, I'm at Lorville");

      final outcome = c.read(commandRunnerProvider).value as LoreReplied;
      expect(outcome.reply.outcome, LoreOutcome.noted);
      expect(outcome.reply.answer, "Got it, you're at Lorville on Hurston.");
      expect(injector.events, isEmpty);
    });

    test('runLore bypasses the call-word gate', () async {
      final c = await _boot(FakeInputInjector(), ConsoleLog(), loreDb: await _seedLoreDb());
      addTearDown(c.dispose);

      final reply = await c
          .read(commandRunnerProvider.notifier)
          .runLore('where do i buy a laser repeater');

      expect(reply, isNotNull);
      expect(reply!.outcome, LoreOutcome.asked);
    });

    test('a help question answers even with no call word and lore off — '
        "it's not a corpus feature", () async {
      final c = await _boot(FakeInputInjector(), ConsoleLog());
      addTearDown(c.dispose);
      await c.read(loreEnabledProvider.notifier).set(false);

      await c.read(commandRunnerProvider.notifier).ask('what can you help me with?');

      final outcome = c.read(commandRunnerProvider).value;
      expect(outcome, isA<LoreReplied>());
      expect((outcome as LoreReplied).reply.answer,
          contains('No commands are turned on yet'));
    });

    test('an addressed help question still works through the full pipeline',
        () async {
      final c = await _boot(FakeInputInjector(), ConsoleLog());
      addTearDown(c.dispose);
      await enableAllCommands(c);

      await c
          .read(commandRunnerProvider.notifier)
          .ask('ship, what can you help me with?');

      final outcome = c.read(commandRunnerProvider).value;
      expect(outcome, isA<LoreReplied>());
      expect((outcome as LoreReplied).reply.answer, contains('I can help with'));
    });
  });

  group('pilot profile', () {
    Future<ProviderContainer> boot() async {
      final c = await _boot(FakeInputInjector(), ConsoleLog(), loreDb: await _seedLoreDb());
      addTearDown(c.dispose);
      await enableAllCommands(c);
      return c;
    }

    test('an addressed statement is learned, said back, and never run as a command', () async {
      final c = await boot();
      final runner = c.read(commandRunnerProvider.notifier);
      await runner.run('ship, I bought a Gladius', trace: TraceRecorder());
      final learned = c.read(chatLogProvider).last as LearnedFact;
      expect(learned.text, 'Noted: you own a Gladius.');
      expect(learned.changeId, isNotNull);
      expect(c.read(commandRunnerProvider).value, isA<ProfileReplied>());
      final pilot = await (await c.read(pilotProfileRepositoryProvider.future)).snapshot();
      expect(pilot.ships.single.name, 'Gladius');
    });

    test('spoken without the call word, a statement changes nothing (talk on comms); '
        'typed, it needs none', () async {
      final c = await boot();
      final runner = c.read(commandRunnerProvider.notifier);
      await runner.run('I bought a Gladius', trace: TraceRecorder());
      expect(c.read(chatLogProvider), isEmpty);
      await runner.ask('I mined 32 SCU of Quantainium');
      expect((c.read(chatLogProvider).last as LearnedFact).text,
          'Noted: 32 SCU of Quantainium, 32 SCU in total.');
      final pilot = await (await c.read(pilotProfileRepositoryProvider.future)).snapshot();
      expect(pilot.ships, isEmpty);
      expect(pilot.scuOf('Quantanium'), 32);
    });

    test('"scratch that" and the chat\'s Undo take a change back', () async {
      final c = await boot();
      final runner = c.read(commandRunnerProvider.notifier);
      await runner.ask('I bought a Gladius');
      await runner.run('ship, scratch that', trace: TraceRecorder());
      expect((c.read(chatLogProvider).last as LearnedFact).text, 'Undone: a Gladius added.');
      await runner.ask('I mined 10 SCU of Quantainium');
      final id = (c.read(chatLogProvider).last as LearnedFact).changeId!;
      await runner.undoChange(id);
      expect((c.read(chatLogProvider).last as LearnedFact).text,
          'Undone: 10 SCU of Quantainium added.');
      final pilot = await (await c.read(pilotProfileRepositoryProvider.future)).snapshot();
      expect(pilot.isEmpty, isTrue);
    });

    test('a question about the pilot\'s own things is answered from the profile', () async {
      final c = await boot();
      final runner = c.read(commandRunnerProvider.notifier);
      await runner.ask('I bought a Gladius');
      await runner.ask('What ships do I own?');
      expect((c.read(chatLogProvider).last as ProfileAnswer).text, 'You own a Gladius.');
    });
  });
}
