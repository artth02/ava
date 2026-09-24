import 'package:ava/core/audio/fake_microphone_service.dart';
import 'package:ava/core/audio/fake_tts_speaker.dart';
import 'package:ava/core/logging/console_log.dart';
import 'package:ava/core/platform/focus_guard_fake.dart';
import 'package:ava/core/platform/input_injector_fake.dart';
import 'package:ava/game/data/db/database.dart';
import 'package:ava/game/data/intent/fake_intent_parser.dart';
import 'package:ava/game/data/keybind/default_keymap_repository.dart';
import 'package:ava/data/settings/settings_store.dart';
import 'package:ava/game/domain/lore/lore_reply.dart';
import 'package:ava/game/domain/usecases/execute_voice_command.dart';
import 'package:ava/game/domain/utterance_outcome.dart';
import 'package:ava/presentation/providers/app_providers.dart';
import 'package:ava/presentation/providers/audio_providers.dart';
import 'package:ava/presentation/providers/lore_providers.dart';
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
          .overrideWith((ref, engine) => FakeTtsSpeaker(engine: engine)),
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
      textEmbedderProvider.overrideWith((ref) async => null),
      // The LLM path probes disk through path_provider too; none of these
      // tests exercise it, so keep lore in template mode.
      llmFilesInstalledProvider.overrideWith((ref) async => false),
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
          specsJson: '{}',
        ));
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
    expect(c.read(lastExecutedCommandProvider)?.label, 'Toggle landing gear');
    // The card shows the key that was pressed.
    expect(c.read(lastExecutedCommandProvider)!.keys.map((k) => k.rawInput),
        ['N']);
  });

  test('game not focused: nothing injected, but the card records a warning',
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
    final last = c.read(lastExecutedCommandProvider);
    expect(last?.status, CommandRunStatus.notInjected);
    expect(last?.label, 'Toggle landing gear');
    // Withheld, but the card still shows which key it would have pressed.
    expect(last?.keys.map((k) => k.rawInput), ['N']);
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
}
