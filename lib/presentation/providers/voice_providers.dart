import 'dart:io';
import 'dart:ui' show Locale;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/audio/fake_tts_capability_service.dart';
import '../../core/audio/tts_capability_service.dart';
import '../../domain/entities/assistant_language.dart';
import '../../domain/entities/tts_voice.dart';
import '../../domain/tts_voice_catalog.dart';
import 'app_providers.dart';

// ---------------------------------------------------------------------------
// UI display language — persisted, independent of the assistant language.
// ---------------------------------------------------------------------------

final uiLocaleProvider =
    NotifierProvider<UiLocaleController, Locale?>(UiLocaleController.new);

class UiLocaleController extends Notifier<Locale?> {
  @override
  Locale? build() {
    final code = ref.watch(settingsStoreProvider).uiLocaleCode;
    return code == null ? null : Locale(code);
  }

  /// [locale] null = follow the OS.
  Future<void> select(Locale? locale) async {
    await ref.read(settingsStoreProvider).setUiLocaleCode(locale?.languageCode);
    state = locale;
  }
}

// ---------------------------------------------------------------------------
// Assistant language — what A.V.A listens & speaks. Independent of the UI.
// ---------------------------------------------------------------------------

final assistantLanguageProvider =
    NotifierProvider<AssistantLanguageController, AssistantLanguage>(
  AssistantLanguageController.new,
);

class AssistantLanguageController extends Notifier<AssistantLanguage> {
  @override
  AssistantLanguage build() {
    final saved = ref.watch(settingsStoreProvider).assistantLanguageTag;
    if (saved != null) return AssistantLanguage.fromTag(saved);

    // First run: seed from the UI locale, else the OS locale.
    final ui = ref.watch(uiLocaleProvider);
    final code =
        ui?.languageCode ?? Platform.localeName.split(RegExp('[_-]')).first;
    return AssistantLanguage.fromLocaleCode(code);
  }

  Future<void> select(AssistantLanguage language) async {
    await ref
        .read(settingsStoreProvider)
        .setAssistantLanguageTag(language.tag);
    state = language;
    ref.read(consoleLogProvider).info('Assistant language: ${language.tag}');
  }
}

// ---------------------------------------------------------------------------
// TTS voice catalogue + availability.
// ---------------------------------------------------------------------------

final ttsCapabilityServiceProvider = Provider<TtsCapabilityService>((ref) {
  final isDesktop =
      Platform.isWindows || Platform.isMacOS || Platform.isLinux;
  return isDesktop
      ? const DefaultTtsCapabilityService()
      : FakeTtsCapabilityService();
});

/// Live network + Kokoro-model facts. Invalidate to re-probe.
final ttsCapabilitiesProvider = FutureProvider<TtsCapabilities>(
  (ref) => ref.watch(ttsCapabilityServiceProvider).probe(),
);

typedef VoiceOption = ({TtsVoice voice, VoiceAvailability availability});

/// All voices for the current assistant language, each tagged with its live
/// availability. Edge voices first (default), then offline Kokoro voices.
final voiceOptionsProvider = FutureProvider<List<VoiceOption>>((ref) async {
  final lang = ref.watch(assistantLanguageProvider);
  final caps = await ref.watch(ttsCapabilitiesProvider.future);
  final voices = voicesFor(lang.tag).toList()
    ..sort((a, b) {
      if (a.engine != b.engine) return a.engine == TtsEngine.edge ? -1 : 1;
      if (a.isDefault != b.isDefault) return a.isDefault ? -1 : 1;
      return a.label.compareTo(b.label);
    });
  return [
    for (final v in voices) (voice: v, availability: caps.availabilityOf(v)),
  ];
});

/// Chosen reply voice for the current assistant language. Remembered per
/// language (switching language restores that language's last choice).
final selectedVoiceProvider =
    NotifierProvider<SelectedVoice, TtsVoice>(SelectedVoice.new);

class SelectedVoice extends Notifier<TtsVoice> {
  @override
  TtsVoice build() {
    final lang = ref.watch(assistantLanguageProvider);
    final store = ref.watch(settingsStoreProvider);
    return voiceById(store.ttsVoiceId(lang.tag)) ?? defaultVoiceFor(lang.tag);
  }

  Future<void> select(TtsVoice voice) async {
    final lang = ref.read(assistantLanguageProvider);
    await ref.read(settingsStoreProvider).setTtsVoiceId(lang.tag, voice.id);
    state = voice;
    ref.read(consoleLogProvider).info('Voice: ${voice.id}');
  }
}
