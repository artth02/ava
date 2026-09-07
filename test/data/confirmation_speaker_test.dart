import 'package:ava/core/audio/fake_microphone_service.dart';
import 'package:ava/core/audio/fake_tts_speaker.dart';
import 'package:ava/core/platform/input_injector_fake.dart';
import 'package:ava/core/logging/console_log.dart';
import 'package:ava/core/process/ollama_process_manager.dart';
import 'package:ava/data/intent/fake_intent_parser.dart';
import 'package:ava/data/keybind/default_keymap_repository.dart';
import 'package:ava/data/settings/settings_store.dart';
import 'package:ava/domain/entities/assistant_language.dart';
import 'package:ava/domain/entities/tts_voice.dart';
import 'package:ava/presentation/providers/app_providers.dart';
import 'package:ava/presentation/providers/audio_providers.dart';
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
      assetKey: 'assets/defaults/star_citizen_keybinds.json',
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
        runtimeProvider.overrideWith(
          (ref) async => AvaRuntime(
            ollamaStatus: OllamaStatus.unavailable,
            keybinds: keybinds,
            intentParser: const FakeIntentParser(),
          ),
        ),
      ],
    );
    addTearDown(c.dispose);
    await c.read(runtimeProvider.future);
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

  test('the confirmation is spoken in the assistant language', () async {
    final speakers = <TtsEngine, FakeTtsSpeaker>{};
    final c = await boot(speakers);
    await c
        .read(assistantLanguageProvider.notifier)
        .select(AssistantLanguage.ptBR);

    await c.read(commandRunnerProvider.notifier).run('nave, baixar o trem de pouso');
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(speakers[TtsEngine.edge]!.spoken.single.text, 'Trem acionado.');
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

  test('nothing is spoken when spoken replies are off', () async {
    final speakers = <TtsEngine, FakeTtsSpeaker>{};
    final c = await boot(speakers);
    await c.read(spokenRepliesProvider.notifier).set(false);

    await c.read(commandRunnerProvider.notifier).run('ship, raise the landing gear');
    await Future<void>.delayed(const Duration(milliseconds: 20));

    expect(speakers[TtsEngine.edge]?.spoken ?? const [], isEmpty);
    // command still executed
    expect(c.read(commandRunnerProvider).valueOrNull?.didExecute, isTrue);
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
