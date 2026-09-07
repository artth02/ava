import 'package:ava/core/audio/fake_microphone_service.dart';
import 'package:ava/core/audio/fake_tts_speaker.dart';
import 'package:ava/core/logging/console_log.dart';
import 'package:ava/core/platform/input_injector_fake.dart';
import 'package:ava/core/process/ollama_process_manager.dart';
import 'package:ava/data/intent/fake_intent_parser.dart';
import 'package:ava/data/keybind/default_keymap_repository.dart';
import 'package:ava/data/settings/settings_store.dart';
import 'package:ava/domain/usecases/execute_voice_command.dart';
import 'package:ava/presentation/providers/app_providers.dart';
import 'package:ava/presentation/providers/audio_providers.dart';
import 'package:ava/presentation/providers/voice_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/pipeline_overrides.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('commandRunnerProvider.run executes the pipeline end to end', () async {
    SharedPreferences.setMockInitialValues({});
    final store = await SettingsStore.open();
    final log = ConsoleLog();
    final injector = FakeInputInjector();

    final keybinds = DefaultKeymapRepository(
      assetKey: 'assets/defaults/star_citizen_keybinds.json',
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

    // executeVoiceCommandProvider must resolve (this is what _submit reads).
    await c.read(runtimeProvider.future);
    await enableAllCommands(c);
    expect(c.read(executeVoiceCommandProvider), isA<ExecuteVoiceCommand>());

    await c
        .read(commandRunnerProvider.notifier)
        .run('ship, raise the landing gear');

    final result = c.read(commandRunnerProvider).valueOrNull;
    expect(result?.outcome, CommandOutcome.executed);
    expect(injector.events, ['+31', '-31']);

    final logText = log.history.map((e) => e.message).join('\n');
    expect(logText, contains('raise the landing gear'));
    expect(logText, contains('Executed: Toggle landing gear'));
  });

  test('a transcript without a ship name is ignored', () async {
    SharedPreferences.setMockInitialValues({});
    final store = await SettingsStore.open();
    final injector = FakeInputInjector();
    final keybinds = DefaultKeymapRepository(
      assetKey: 'assets/defaults/star_citizen_keybinds.json',
      fromAsset: false,
    );
    await keybinds.load();

    final c = ProviderContainer(
      overrides: [
        settingsStoreProvider.overrideWithValue(store),
        consoleLogProvider.overrideWithValue(ConsoleLog()),
        microphoneServiceProvider.overrideWithValue(FakeMicrophoneService()),
        inputInjectorProvider.overrideWithValue(injector),
        ttsSpeakerProvider
            .overrideWith((ref, engine) => FakeTtsSpeaker(engine: engine)),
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

    await c.read(commandRunnerProvider.notifier).run('raise the landing gear');

    expect(c.read(commandRunnerProvider).valueOrNull, isNull);
    expect(injector.events, isEmpty);
  });
}
