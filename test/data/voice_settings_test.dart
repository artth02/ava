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
        // The real speaker loads Kokoro; use a catalogue-backed fake.
        ttsSpeakerProvider
            .overrideWith((ref) => FakeTtsSpeaker(voices: kTtsVoiceCatalog)),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('the default voice is the British one', () async {
    final c = await make();
    expect(c.read(selectedVoiceProvider).id, 'bf_emma');
  });

  test('voice and volume persist across containers', () async {
    final c1 = await make();
    await c1.read(selectedVoiceProvider.notifier).select(voiceById('am_michael')!);
    await c1.read(ttsVolumeProvider.notifier).set(0.35);

    final c2 = await make();
    expect(c2.read(selectedVoiceProvider).id, 'am_michael');
    expect(c2.read(ttsVolumeProvider), closeTo(0.35, 1e-9));
  });

  test('a voice picked before Edge and system were removed is kept', () async {
    // Kokoro's pick lived under `tts.voice.kokoro` when there were three
    // sources; the update must not reset it.
    SharedPreferences.setMockInitialValues({
      'tts.source': 'kokoro',
      'tts.voice.kokoro': 'bm_george',
      'tts.voice.edge': 'en-US-AvaNeural',
    });
    final c = await make();
    expect(c.read(selectedVoiceProvider).id, 'bm_george');
  });

  test('a saved voice that is no longer in the catalogue falls back to the default',
      () async {
    SharedPreferences.setMockInitialValues({'tts.voice.kokoro': 'en-US-AvaNeural'});
    final c = await make();
    expect(c.read(selectedVoiceProvider).id, 'bf_emma');
  });

  test('voices are ready once the model is installed', () async {
    final c = await make(caps: FakeTtsCapabilityService(kokoroModel: true));
    final opts = await c.read(voiceOptionsProvider.future);
    expect(opts.map((o) => o.voice.id), containsAll(['bf_emma', 'am_michael']));
    final kokoro = opts.where((o) => o.voice.engine == TtsEngine.kokoro);
    expect(kokoro.every((o) => o.availability == VoiceAvailability.ready), isTrue);
    // Thursday waits for her own download, whatever Kokoro has.
    expect(opts.singleWhere((o) => o.voice.id == kQwenThursdayVoiceId).availability,
        VoiceAvailability.needsModel);
  });

  test('Thursday is ready once her engine and models are installed', () async {
    final c = await make(caps: FakeTtsCapabilityService(kokoroModel: false, qwenVoice: true));
    final opts = await c.read(voiceOptionsProvider.future);
    expect(opts.singleWhere((o) => o.voice.id == kQwenThursdayVoiceId).availability,
        VoiceAvailability.ready);
  });

  test('voices ask for the model until it is downloaded', () async {
    final c = await make(caps: FakeTtsCapabilityService(kokoroModel: false));
    final opts = await c.read(voiceOptionsProvider.future);
    expect(opts, isNotEmpty);
    expect(
      opts.every((o) => o.availability == VoiceAvailability.needsModel),
      isTrue,
    );
  });

  test('both English accents are offered', () async {
    final c = await make(caps: FakeTtsCapabilityService(kokoroModel: true));
    final tags = (await c.read(voiceOptionsProvider.future))
        .map((o) => o.voice.languageTag)
        .toSet();
    expect(tags, containsAll(['en-US', 'en-GB']));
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
