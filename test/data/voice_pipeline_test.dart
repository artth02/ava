import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:ava/domain/entities/audio_input_device.dart';
import 'package:ava/core/audio/fake_microphone_service.dart';
import 'package:ava/core/audio/fake_speech_transcriber.dart';
import 'package:ava/core/audio/fake_tts_speaker.dart';
import 'package:ava/core/audio/speech_transcriber.dart';
import 'package:ava/core/logging/console_log.dart';
import 'package:ava/core/platform/input_injector_fake.dart';
import 'package:ava/core/process/ollama_process_manager.dart';
import 'package:ava/game/data/intent/fake_intent_parser.dart';
import 'package:ava/game/data/keybind/default_keymap_repository.dart';
import 'package:ava/data/settings/settings_store.dart';
import 'package:ava/presentation/providers/app_providers.dart';
import 'package:ava/presentation/providers/audio_providers.dart';
import 'package:ava/presentation/providers/listening_providers.dart';
import 'package:ava/presentation/providers/voice_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../support/pipeline_overrides.dart';

Uint8List _tone(int ms, {double amp = 0.0}) {
  final n = 16000 * ms ~/ 1000;
  final out = Uint8List(n * 2);
  final bd = ByteData.sublistView(out);
  for (var i = 0; i < n; i++) {
    bd.setInt16(
      i * 2,
      amp == 0 ? 0 : (math.sin(2 * math.pi * 300 * i / 16000) * amp * 32767).round(),
      Endian.little,
    );
  }
  return out;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<ProviderContainer> make({
    required FakeMicrophoneService mic,
    required SpeechTranscriber stt,
    required FakeInputInjector injector,
    ConsoleLog? log,
  }) async {
    final store = await SettingsStore.open();
    final keybinds = DefaultKeymapRepository(
      assetKey: 'assets/game/defaults/star_citizen_keybinds.json',
      fromAsset: false,
    );
    await keybinds.load();

    final c = ProviderContainer(
      overrides: [
        settingsStoreProvider.overrideWithValue(store),
        consoleLogProvider.overrideWithValue(log ?? ConsoleLog()),
        microphoneServiceProvider.overrideWithValue(mic),
        speechTranscriberProvider.overrideWithValue(stt),
        speechEngineBootProvider.overrideWith((ref) async {}),
        inputInjectorProvider.overrideWithValue(injector),
        ttsSpeakerProvider
            .overrideWith((ref, engine) => FakeTtsSpeaker(engine: engine)),
        testShipLexiconOverride,
        testFocusGuardOverride,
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

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('enabled without permission -> blockedBy permission, not running',
      () async {
    final c = await make(
      mic: FakeMicrophoneService(permission: false),
      stt: FakeSpeechTranscriber(),
      injector: FakeInputInjector(),
    );
    c.listen(voicePipelineProvider, (_, _) {}); // keep alive

    await c.read(continuousListeningProvider.notifier).set(true);
    await Future<void>.delayed(const Duration(milliseconds: 20));

    final s = c.read(voicePipelineProvider);
    expect(s.enabled, isTrue);
    expect(s.running, isFalse);
    expect(s.blockedBy, VoiceBlock.permission);
  });

  test('enabled with permission + ready engine -> speech becomes a command',
      () async {
    final mic = FakeMicrophoneService();
    final injector = FakeInputInjector();
    final c = await make(
      mic: mic,
      stt: FakeSpeechTranscriber(scripted: ['ship, raise the landing gear']),
      injector: injector,
    );
    c.listen(voicePipelineProvider, (_, _) {});

    await c.read(continuousListeningProvider.notifier).set(true);
    // let the pipeline reconcile + open the stream
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(c.read(voicePipelineProvider).running, isTrue);
    expect(mic.isStreaming, isTrue);

    mic
      ..emit(_tone(300))
      ..emit(_tone(700, amp: 0.3))
      ..emit(_tone(1000));
    await Future<void>.delayed(const Duration(milliseconds: 500));

    expect(injector.events, ['+31', '-31']); // landing gear = N
  });

  test('toggling off stops the stream', () async {
    final mic = FakeMicrophoneService();
    final c = await make(
      mic: mic,
      stt: FakeSpeechTranscriber(),
      injector: FakeInputInjector(),
    );
    c.listen(voicePipelineProvider, (_, _) {});

    await c.read(continuousListeningProvider.notifier).set(true);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(mic.isStreaming, isTrue);

    await c.read(continuousListeningProvider.notifier).set(false);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(mic.isStreaming, isFalse);
    expect(c.read(voicePipelineProvider).running, isFalse);
  });

  test('rapid dependency churn never trips the mic-drop guard', () async {
    final mic = FakeMicrophoneService();
    final log = ConsoleLog();
    final c = await make(
      mic: mic,
      stt: FakeSpeechTranscriber(fallback: 'x'),
      injector: FakeInputInjector(),
      log: log,
    );
    c.listen(voicePipelineProvider, (_, _) {});

    // hammer the toggle + device selection, the way settling providers do
    for (var i = 0; i < 6; i++) {
      unawaited(c.read(continuousListeningProvider.notifier).set(i.isEven));
      final id = i.isEven ? 'mic-usb-01' : 'mic-array-01';
      unawaited(c.read(selectedMicProvider.notifier).select(
            AudioInputDevice(id: id, label: id),
          ));
    }
    await Future<void>.delayed(const Duration(milliseconds: 150));
    // settle ON
    await c.read(continuousListeningProvider.notifier).set(true);
    await Future<void>.delayed(const Duration(milliseconds: 150));

    expect(c.read(voicePipelineProvider).running, isTrue);
    expect(mic.isStreaming, isTrue);
    expect(
      log.history.where((e) => e.message.contains('keeps dropping')),
      isEmpty,
    );
  });
}
