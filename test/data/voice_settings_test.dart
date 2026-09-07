import 'dart:ui';

import 'package:ava/core/audio/fake_tts_capability_service.dart';
import 'package:ava/data/settings/settings_store.dart';
import 'package:ava/domain/entities/assistant_language.dart';
import 'package:ava/domain/entities/tts_voice.dart';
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

  test('selected voice: language default, remembered per language', () async {
    final c = await make();
    await c
        .read(assistantLanguageProvider.notifier)
        .select(AssistantLanguage.ptBR);
    expect(c.read(selectedVoiceProvider).id, 'pt-BR-FranciscaNeural');

    await c.read(selectedVoiceProvider.notifier).select(
          const TtsVoice(
            id: 'pf_dora',
            label: 'Dora',
            languageTag: 'pt-BR',
            engine: TtsEngine.kokoro,
            gender: VoiceGender.female,
          ),
        );

    await c
        .read(assistantLanguageProvider.notifier)
        .select(AssistantLanguage.enUS);
    expect(c.read(selectedVoiceProvider).id, 'en-US-AvaNeural');

    await c
        .read(assistantLanguageProvider.notifier)
        .select(AssistantLanguage.ptBR);
    expect(c.read(selectedVoiceProvider).id, 'pf_dora');
  });

  test('voice availability reflects network + kokoro model state', () async {
    final c = await make(
      caps: FakeTtsCapabilityService(network: true, kokoroModel: false),
    );
    final opts = await c.read(voiceOptionsProvider.future);

    final edge = opts.firstWhere((o) => o.voice.engine == TtsEngine.edge);
    final kokoro = opts.firstWhere((o) => o.voice.engine == TtsEngine.kokoro);
    expect(edge.availability, VoiceAvailability.ready);
    expect(kokoro.availability, VoiceAvailability.needsModel);
  });

  test('offline: edge voices report needsNetwork', () async {
    final c = await make(
      caps: FakeTtsCapabilityService(network: false, kokoroModel: true),
    );
    final opts = await c.read(voiceOptionsProvider.future);
    expect(opts.first.availability, VoiceAvailability.needsNetwork);
  });
}
