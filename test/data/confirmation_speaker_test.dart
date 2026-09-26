import 'package:ava/core/audio/fake_microphone_service.dart';
import 'package:ava/core/audio/fake_tts_speaker.dart';
import 'package:ava/core/platform/input_injector_fake.dart';
import 'package:ava/core/logging/console_log.dart';
import 'package:ava/game/data/intent/fake_intent_parser.dart';
import 'package:ava/game/data/keybind/default_keymap_repository.dart';
import 'package:ava/data/settings/settings_store.dart';
import 'package:ava/domain/entities/tts_voice.dart';
import 'package:ava/game/domain/utterance_outcome.dart';
import 'package:ava/presentation/providers/app_providers.dart';
import 'package:ava/presentation/providers/audio_providers.dart';
import 'package:ava/presentation/providers/lore_providers.dart';
import 'package:ava/presentation/providers/voice_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/pipeline_overrides.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<ProviderContainer> boot(Map<TtsEngine, FakeTtsSpeaker> speakers) async {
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
          (ref, engine) => speakers[engine] ??= FakeTtsSpeaker(engine: engine),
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
    final speakers = <TtsEngine, FakeTtsSpeaker>{};
    final c = await boot(speakers);
    await c.read(ttsVolumeProvider.notifier).set(0.5);

    await c.read(commandRunnerProvider.notifier).run('ship, raise the landing gear');
    await Future<void>.delayed(const Duration(milliseconds: 20));

    final edge = speakers[TtsEngine.edge]!;
    expect(edge.spoken.single.text, 'Gear cycled.'); // reply, not label
    expect(edge.spoken.single.volume, 0.5);
  });

  test('the confirmation text is the catalogue reply', () async {
    final speakers = <TtsEngine, FakeTtsSpeaker>{};
    final c = await boot(speakers);

    await c
        .read(commandRunnerProvider.notifier)
        .run('ship, lower the landing gear');
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(speakers[TtsEngine.edge]!.spoken.single.text, 'Gear cycled.');
  });

  test('switching source routes speech to the other engine', () async {
    final speakers = <TtsEngine, FakeTtsSpeaker>{};
    final c = await boot(speakers);
    await c.read(speechSourceProvider.notifier).select(TtsEngine.system);

    await c.read(commandRunnerProvider.notifier).run('ship, raise the landing gear');
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(speakers[TtsEngine.system]!.spoken, hasLength(1));
    expect(speakers[TtsEngine.edge]?.spoken ?? const [], isEmpty);
  });

  test('the speed setting and the voice\'s own language reach the speaker',
      () async {
    final speakers = <TtsEngine, FakeTtsSpeaker>{};
    final c = await boot(speakers);
    await c.read(speechSourceProvider.notifier).select(TtsEngine.kokoro);
    await c.read(ttsSpeedProvider.notifier).set(1.4);
    await c.read(ttsPitchProvider.notifier).set(-1.5);

    await c.read(commandRunnerProvider.notifier).run('ship, raise the landing gear');
    await Future<void>.delayed(const Duration(milliseconds: 20));

    final said = speakers[TtsEngine.kokoro]!.spoken.single;
    expect(said.voiceId, 'bf_emma'); // Kokoro's default is British
    expect(said.languageTag, 'en-GB'); // asked in the accent it speaks
    expect(said.speed, 1.4);
    expect(said.pitch, -1.5);
  });

  test('nothing is spoken when spoken replies are off', () async {
    final speakers = <TtsEngine, FakeTtsSpeaker>{};
    final c = await boot(speakers);
    await c.read(spokenRepliesProvider.notifier).set(false);

    await c.read(commandRunnerProvider.notifier).run('ship, raise the landing gear');
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(speakers[TtsEngine.edge]?.spoken ?? const [], isEmpty);
    // command still executed
    final outcome = c.read(commandRunnerProvider).value as CommandRan?;
    expect(outcome?.result.didExecute, isTrue);
  });

  test('nothing is spoken when the speaker is unavailable', () async {
    final speakers = {
      TtsEngine.edge: FakeTtsSpeaker(engine: TtsEngine.edge, available: false),
    };
    final c = await boot(speakers);

    await c.read(commandRunnerProvider.notifier).run('ship, raise the landing gear');
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(speakers[TtsEngine.edge]!.spoken, isEmpty);
  });
}
