import 'dart:ui';

import 'package:ava/core/audio/fake_tts_capability_service.dart';
import 'package:ava/core/audio/fake_tts_speaker.dart';
import 'package:ava/data/settings/settings_store.dart';
import 'package:ava/domain/entities/assistant_language.dart';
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

  test('UI language and assistant language are independent', () async {
    final c = await make();
    await c.read(uiLocaleProvider.notifier).select(const Locale('pt'));
    await c
        .read(assistantLanguageProvider.notifier)
        .select(AssistantLanguage.enUS);

    expect(c.read(uiLocaleProvider), const Locale('pt'));
    expect(c.read(assistantLanguageProvider), AssistantLanguage.enUS);
  });

  test('assistant language persists across containers', () async {
    final c1 = await make();
    await c1
        .read(assistantLanguageProvider.notifier)
        .select(AssistantLanguage.ptBR);

    final c2 = await make();
    expect(c2.read(assistantLanguageProvider), AssistantLanguage.ptBR);
  });

  test('default voice: catalogue default for the source + language', () async {
    final c = await make();
    await c
        .read(assistantLanguageProvider.notifier)
        .select(AssistantLanguage.ptBR);
    // Source defaults to Edge.
    expect(c.read(selectedVoiceProvider).id, 'pt-BR-FranciscaNeural');
  });

  test('voice choice is remembered per (source, language)', () async {
    final c = await make();
    await c
        .read(assistantLanguageProvider.notifier)
        .select(AssistantLanguage.ptBR);
    await c.read(speechSourceProvider.notifier).select(TtsEngine.kokoro);
    await c.read(selectedVoiceProvider.notifier).select(
          const TtsVoice(
            id: 'pm_alex',
            label: 'Alex',
            languageTag: 'pt-BR',
            engine: TtsEngine.kokoro,
            gender: VoiceGender.male,
          ),
        );

    // Back to Edge → its own default, not the kokoro pick.
    await c.read(speechSourceProvider.notifier).select(TtsEngine.edge);
    expect(c.read(selectedVoiceProvider).id, 'pt-BR-FranciscaNeural');

    // Kokoro again → restores the remembered pick.
    await c.read(speechSourceProvider.notifier).select(TtsEngine.kokoro);
    expect(c.read(selectedVoiceProvider).id, 'pm_alex');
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

  test('kokoro is listed but marked unsupported in this build', () async {
    final c = await make();
    await c.read(speechSourceProvider.notifier).select(TtsEngine.kokoro);
    final opts = await c.read(voiceOptionsProvider.future);
    expect(opts, isNotEmpty);
    expect(
      opts.every((o) => o.availability == VoiceAvailability.unsupported),
      isTrue,
    );
  });
}
