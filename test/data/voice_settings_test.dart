import 'package:ava/core/audio/fake_tts_capability_service.dart';
import 'package:ava/core/audio/fake_tts_speaker.dart';
import 'package:ava/data/settings/settings_store.dart';
import 'package:ava/domain/entities/tts_voice.dart';
import 'package:ava/domain/tts_voice_catalog.dart';
import 'package:ava/presentation/providers/app_providers.dart';
import 'package:ava/presentation/providers/voice_providers.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<ProviderContainer> make({FakeTtsCapabilityService? caps}) async {
    final store = await SettingsStore.open();
    final c = ProviderContainer(
      overrides: [
        settingsStoreProvider.overrideWithValue(store),
        if (caps != null) ttsCapabilityServiceProvider.overrideWithValue(caps),
        // Real speakers hit flutter_tts / the network; use catalogue-backed fakes.
        ttsSpeakerProvider.overrideWith(
          (ref, engine) => FakeTtsSpeaker(
            engine: engine,
            voices: [
              for (final v in kTtsVoiceCatalog)
                if (v.engine == engine) v,
            ],
          ),
        ),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('default voice: catalogue default for the source (Edge)', () async {
    final c = await make();
    expect(c.read(selectedVoiceProvider).id, 'en-US-AvaNeural');
  });

  test('voice choice is remembered per source', () async {
    final c = await make();
    await c.read(speechSourceProvider.notifier).select(TtsEngine.kokoro);
    await c.read(selectedVoiceProvider.notifier).select(
          const TtsVoice(
            id: 'am_michael',
            label: 'Michael',
            languageTag: 'en-US',
            engine: TtsEngine.kokoro,
            gender: VoiceGender.male,
          ),
        );

    // Back to Edge → its own default, not the kokoro pick.
    await c.read(speechSourceProvider.notifier).select(TtsEngine.edge);
    expect(c.read(selectedVoiceProvider).id, 'en-US-AvaNeural');

    // Kokoro again → restores the remembered pick.
    await c.read(speechSourceProvider.notifier).select(TtsEngine.kokoro);
    expect(c.read(selectedVoiceProvider).id, 'am_michael');
  });

  test('source + volume persist across containers', () async {
    final c1 = await make();
    await c1.read(speechSourceProvider.notifier).select(TtsEngine.system);
    await c1.read(ttsVolumeProvider.notifier).set(0.35);

    final c2 = await make();
    expect(c2.read(speechSourceProvider), TtsEngine.system);
    expect(c2.read(ttsVolumeProvider), closeTo(0.35, 1e-9));
  });

  test('edge voice availability follows the network probe', () async {
    final ready = await make(
      caps: FakeTtsCapabilityService(network: true, kokoroModel: false),
    );
    expect(
      (await ready.read(voiceOptionsProvider.future)).first.availability,
      VoiceAvailability.ready,
    );

    final offline = await make(
      caps: FakeTtsCapabilityService(network: false, kokoroModel: true),
    );
    expect(
      (await offline.read(voiceOptionsProvider.future)).first.availability,
      VoiceAvailability.needsNetwork,
    );
  });

  test('kokoro voices are ready once the model is installed', () async {
    final c = await make(
      caps: FakeTtsCapabilityService(network: false, kokoroModel: true),
    );
    await c.read(speechSourceProvider.notifier).select(TtsEngine.kokoro);
    final opts = await c.read(voiceOptionsProvider.future);
    expect(opts.map((o) => o.voice.id), containsAll(['bf_emma', 'am_michael']));
    expect(opts.every((o) => o.availability == VoiceAvailability.ready), isTrue);
  });

  test('kokoro voices ask for the model until it is downloaded', () async {
    final c = await make(
      caps: FakeTtsCapabilityService(network: true, kokoroModel: false),
    );
    await c.read(speechSourceProvider.notifier).select(TtsEngine.kokoro);
    final opts = await c.read(voiceOptionsProvider.future);
    expect(opts, isNotEmpty);
    expect(
      opts.every((o) => o.availability == VoiceAvailability.needsModel),
      isTrue,
    );
  });

  test('Kokoro\'s default voice is the British one', () async {
    final c = await make();
    await c.read(speechSourceProvider.notifier).select(TtsEngine.kokoro);
    expect(c.read(selectedVoiceProvider).id, 'bf_emma');
  });

  test('a British Edge voice is offered where English is asked for', () async {
    final c = await make(caps: FakeTtsCapabilityService(network: true));
    final opts = await c.read(voiceOptionsProvider.future);
    expect(
      opts.map((o) => o.voice.id),
      containsAll(['en-US-AvaNeural', 'en-GB-SoniaNeural', 'en-GB-RyanNeural']),
    );
  });

  group('pitch', () {
    test('starts at the voice as trained (0 semitones)', () async {
      final c = await make();
      expect(c.read(ttsPitchProvider), 0.0);
    });

    test('persists across containers', () async {
      final c1 = await make();
      await c1.read(ttsPitchProvider.notifier).set(-1.5);

      final c2 = await make();
      expect(c2.read(ttsPitchProvider), closeTo(-1.5, 1e-9));
    });

    test('is kept inside the supported range, in memory and on disk', () async {
      final c = await make();
      await c.read(ttsPitchProvider.notifier).set(-9);
      expect(c.read(ttsPitchProvider), kTtsPitchMin);
      await c.read(ttsPitchProvider.notifier).set(9);
      expect(c.read(ttsPitchProvider), kTtsPitchMax);
      expect((await SettingsStore.open()).ttsPitch, kTtsPitchMax);
    });

    test('a stored value out of range is pulled back in', () async {
      SharedPreferences.setMockInitialValues({'tts.pitch': -7.0});
      final c = await make();
      expect(c.read(ttsPitchProvider), kTtsPitchMin);
    });
  });

  group('speech speed', () {
    test('starts at the natural pace', () async {
      final c = await make();
      expect(c.read(ttsSpeedProvider), 1.0);
    });

    test('persists across containers', () async {
      final c1 = await make();
      await c1.read(ttsSpeedProvider.notifier).set(1.35);

      final c2 = await make();
      expect(c2.read(ttsSpeedProvider), closeTo(1.35, 1e-9));
    });

    test('is kept inside the supported range, in memory and on disk', () async {
      final c = await make();
      await c.read(ttsSpeedProvider.notifier).set(9);
      expect(c.read(ttsSpeedProvider), kTtsSpeedMax);
      await c.read(ttsSpeedProvider.notifier).set(0);
      expect(c.read(ttsSpeedProvider), kTtsSpeedMin);
      expect((await SettingsStore.open()).ttsSpeed, kTtsSpeedMin);
    });

    test('a stored value out of range is pulled back in', () async {
      SharedPreferences.setMockInitialValues({'tts.speed': 7.0});
      final c = await make();
      expect(c.read(ttsSpeedProvider), kTtsSpeedMax);
    });
  });
}
