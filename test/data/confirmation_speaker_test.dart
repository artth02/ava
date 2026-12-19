import 'package:ava/core/audio/fake_microphone_service.dart';
import 'package:ava/core/audio/fake_tts_speaker.dart';
import 'package:ava/core/platform/input_injector_fake.dart';
import 'package:ava/core/logging/console_log.dart';
import 'package:ava/game/data/intent/fake_intent_parser.dart';
import 'package:ava/game/data/keybind/default_keymap_repository.dart';
import 'package:ava/data/settings/settings_store.dart';
import 'package:ava/game/domain/utterance_outcome.dart';
import 'package:ava/presentation/providers/app_providers.dart';
import 'package:ava/presentation/providers/audio_providers.dart';
import 'package:ava/presentation/providers/chat_providers.dart';
import 'package:ava/presentation/providers/lore_providers.dart';
import 'package:ava/presentation/providers/voice_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/pipeline_overrides.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<ProviderContainer> boot(FakeTtsSpeaker speaker) async {
    final store = await SettingsStore.open();
    final keybinds = DefaultKeymapRepository(
      assetKey: 'assets/game/defaults/star_citizen_keybinds.json',
      fromAsset: false,
    );
    await keybinds.load();
    final c = ProviderContainer(
      overrides: [
        settingsStoreProvider.overrideWithValue(store),
        consoleLogProvider.overrideWithValue(ConsoleLog()),
        inputInjectorProvider.overrideWithValue(FakeInputInjector()),
        microphoneServiceProvider.overrideWithValue(FakeMicrophoneService()),
        ttsSpeakerProvider.overrideWith(
          (ref) => speaker,
        ),
        testShipLexiconOverride,
        testFocusGuardOverride,
        runtimeProvider.overrideWith((ref) async => keybinds),
        intentParserProvider.overrideWith((ref) async => const FakeIntentParser()),
        // Lore isn't under test here, and it would otherwise touch
        // path_provider (getApplicationSupportDirectory) unmocked in this file.
        universeDbProvider.overrideWith((ref) async => null),
        llmFilesInstalledProvider.overrideWith((ref) async => false),
      ],
    );
    addTearDown(c.dispose);
    await c.read(runtimeProvider.future);
    await c.read(intentParserProvider.future);
    await enableAllCommands(c);
    return c;
  }

  test('an executed command is spoken through the active speaker', () async {
    final speaker = FakeTtsSpeaker();
    final c = await boot(speaker);
    await c.read(ttsVolumeProvider.notifier).set(0.5);

    await c.read(commandRunnerProvider.notifier).run('ship, raise the landing gear');
    await Future<void>.delayed(const Duration(milliseconds: 20));


    // A reply line, not the label.
    expect(speaker.spoken.single.text,
        isIn(['Gear up.', 'Raising the gear.', 'Bringing the gear up.']));
    expect(speaker.spoken.single.volume, 0.5);
  });

  test('the confirmation text is the catalogue reply', () async {
    final speaker = FakeTtsSpeaker();
    final c = await boot(speaker);

    await c
        .read(commandRunnerProvider.notifier)
        .run('ship, lower the landing gear');
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(speaker.spoken.single.text,
        isIn(['Gear down.', 'Lowering the gear.', 'Bringing the gear down.']));
  });

  test('the speed setting and the voice\'s own language reach the speaker',
      () async {
    final speaker = FakeTtsSpeaker();
    final c = await boot(speaker);
    await c.read(ttsSpeedProvider.notifier).set(1.4);
    await c.read(ttsPitchProvider.notifier).set(-1.5);

    await c.read(commandRunnerProvider.notifier).run('ship, raise the landing gear');
    await Future<void>.delayed(const Duration(milliseconds: 20));

    final said = speaker.spoken.single;
    expect(said.voiceId, 'bf_emma'); // Kokoro's default is British
    expect(said.languageTag, 'en-GB'); // asked in the accent it speaks
    expect(said.speed, 1.4);
    expect(said.pitch, -1.5);
  });

  test('nothing is spoken when spoken replies are off', () async {
    final speaker = FakeTtsSpeaker();
    final c = await boot(speaker);
    await c.read(spokenRepliesProvider.notifier).set(false);

    await c.read(commandRunnerProvider.notifier).run('ship, raise the landing gear');
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(speaker.spoken, isEmpty);
    // command still executed
    final outcome = c.read(commandRunnerProvider).value as CommandRan?;
    expect(outcome?.result.didExecute, isTrue);
  });

  test('nothing is spoken when the speaker is unavailable', () async {
    final speaker = FakeTtsSpeaker(available: false);
    final c = await boot(speaker);

    await c.read(commandRunnerProvider.notifier).run('ship, raise the landing gear');
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(speaker.spoken, isEmpty);
  });

  group('answers are spoken too', () {
    test('a chat answer (small talk) is said aloud', () async {
      final speaker = FakeTtsSpeaker();
      final c = await boot(speaker);

      await c.read(commandRunnerProvider.notifier).run('ship, thank you');
      await Future<void>.delayed(const Duration(milliseconds: 20));

      final outcome = c.read(commandRunnerProvider).value;
      expect(outcome, isA<LoreReplied>());
      expect(speaker.spoken.single.text, (outcome as LoreReplied).reply.answer);
    });

    test('not when spoken replies are off', () async {
      final speaker = FakeTtsSpeaker();
      final c = await boot(speaker);
      await c.read(spokenRepliesProvider.notifier).set(false);

      await c.read(commandRunnerProvider.notifier).run('ship, thank you');
      await Future<void>.delayed(const Duration(milliseconds: 20));

      expect(c.read(commandRunnerProvider).value, isA<LoreReplied>());
      expect(speaker.spoken, isEmpty);
    });
  });

  group('one reply at a time', () {
    /// Waits (up to 2 s) for [done]: the player resumes capture between
    /// replies, which takes a few event-loop turns.
    Future<void> until(bool Function() done) async {
      for (var i = 0; i < 200 && !done(); i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(done(), isTrue);
    }

    test('a new reply stops the one still speaking, then speaks', () async {
      final speaker = FakeTtsSpeaker(holdPlayback: true);
      final c = await boot(speaker);
      final voice = c.read(confirmationSpeakerProvider);

      final first = voice.speak('A long answer.');
      await until(() => speaker.isPlaying);

      final second = voice.speak('Lights off.');
      await until(() => speaker.spoken.length == 2);
      expect(speaker.stopCount, greaterThanOrEqualTo(1), reason: 'the first was cut off');
      expect(speaker.spoken.map((s) => s.text).toList(), ['A long answer.', 'Lights off.']);

      speaker.finishPlayback();
      await Future.wait([first, second]);
    });

    test('a reply replaced before its audio starts is never said', () async {
      final speaker = FakeTtsSpeaker(holdPlayback: true);
      final c = await boot(speaker);
      final voice = c.read(confirmationSpeakerProvider);

      // The second lands while the first is still getting ready to speak.
      final old = voice.speak('Old.');
      final newer = voice.speak('New.');
      await until(() => speaker.spoken.isNotEmpty);

      expect(speaker.spoken.first.text, 'New.');
      speaker.finishPlayback();
      await Future.wait([old, newer]);
      expect(speaker.spoken.map((s) => s.text).toList(), ['New.']);
    });

    test('stop cuts off the reply and drops the one waiting', () async {
      final speaker = FakeTtsSpeaker(holdPlayback: true);
      final c = await boot(speaker);
      final voice = c.read(confirmationSpeakerProvider);

      final a = voice.speak('One.');
      await until(() => speaker.isPlaying);
      expect(c.read(spokenReplyProvider)?.sounding, isTrue);
      final b = voice.speak('Two.');
      await voice.stop();
      expect(c.read(spokenReplyProvider), isNull);
      await Future.wait([a, b]);

      expect(speaker.spoken.map((s) => s.text).toList(), ['One.']);
      expect(speaker.isPlaying, isFalse);
    });

    test('a command card keeps its line, said or not', () async {
      final speaker = FakeTtsSpeaker();
      final c = await boot(speaker);
      await c.read(spokenRepliesProvider.notifier).set(false);

      await c.read(commandRunnerProvider.notifier).run('ship, raise the landing gear');

      final card = c.read(chatLogProvider).whereType<CommandFeedback>().single;
      expect(spokenLineOf(card), isIn(['Gear up.', 'Raising the gear.', 'Bringing the gear up.']));
      expect(speaker.spoken, isEmpty);
    });

    test('of several queued while one speaks, only the newest is said', () async {
      final speaker = FakeTtsSpeaker(holdPlayback: true);
      final c = await boot(speaker);
      final voice = c.read(confirmationSpeakerProvider);

      final a = voice.speak('One.');
      await until(() => speaker.isPlaying);
      final b = voice.speak('Two.');
      final d = voice.speak('Three.');
      await until(() => speaker.spoken.length == 2);
      speaker.finishPlayback();
      await Future.wait([a, b, d]);

      expect(speaker.spoken.map((s) => s.text).toList(), ['One.', 'Three.']);
    });
  });
}
