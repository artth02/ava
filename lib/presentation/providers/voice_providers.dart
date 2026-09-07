import 'dart:io';
import 'dart:math';
import 'dart:ui' show Locale;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/audio/edge_tts_speaker.dart';
import '../../core/audio/fake_tts_capability_service.dart';
import '../../core/audio/fake_tts_speaker.dart';
import '../../core/audio/kokoro_tts_speaker.dart';
import '../../core/audio/system_tts_speaker.dart';
import '../../core/audio/tts_capability_service.dart';
import '../../core/audio/tts_speaker.dart';
import '../../domain/entities/assistant_language.dart';
import '../../domain/entities/tts_voice.dart';
import '../../domain/tts_test_phrases.dart';
import '../../domain/tts_voice_catalog.dart';
import 'app_providers.dart';
import 'listening_providers.dart';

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
// TTS: source (engine) · voice · volume · speakers.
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

/// One [TtsSpeaker] per engine. Off-desktop every engine is a [FakeTtsSpeaker].
final ttsSpeakerProvider =
    Provider.family<TtsSpeaker, TtsEngine>((ref, engine) {
  final isDesktop =
      Platform.isWindows || Platform.isMacOS || Platform.isLinux;
  if (!isDesktop) return FakeTtsSpeaker(engine: engine);

  final log = ref.watch(consoleLogProvider);
  final TtsSpeaker speaker = switch (engine) {
    TtsEngine.edge => EdgeTtsSpeaker(log: log),
    TtsEngine.kokoro => KokoroTtsSpeaker(log: log),
    TtsEngine.system => SystemTtsSpeaker(log: log),
  };
  ref.onDispose(speaker.dispose);
  return speaker;
});

/// Chosen voice source. Persisted; defaults to Edge (catalogue default).
final speechSourceProvider =
    NotifierProvider<SpeechSource, TtsEngine>(SpeechSource.new);

class SpeechSource extends Notifier<TtsEngine> {
  @override
  TtsEngine build() {
    final saved = ref.watch(settingsStoreProvider).ttsSource;
    return TtsEngine.values.firstWhere(
      (e) => e.name == saved,
      orElse: () => TtsEngine.edge,
    );
  }

  Future<void> select(TtsEngine engine) async {
    await ref.read(settingsStoreProvider).setTtsSource(engine.name);
    state = engine;
    ref.read(consoleLogProvider).info('Voice source: ${engine.name}');
  }
}

final activeTtsSpeakerProvider = Provider<TtsSpeaker>(
  (ref) => ref.watch(ttsSpeakerProvider(ref.watch(speechSourceProvider))),
);

/// Reply volume, 0..1. Persisted.
final ttsVolumeProvider =
    NotifierProvider<TtsVolume, double>(TtsVolume.new);

class TtsVolume extends Notifier<double> {
  @override
  double build() => ref.watch(settingsStoreProvider).ttsVolume;

  Future<void> set(double v) async {
    final clamped = v.clamp(0.0, 1.0);
    await ref.read(settingsStoreProvider).setTtsVolume(clamped);
    state = clamped;
  }
}

/// Whether A.V.A speaks a confirmation after a command. Off = execute silently
/// (no synthesis, playback or mic-mute). Independent of continuous listening.
final spokenRepliesProvider =
    NotifierProvider<SpokenReplies, bool>(SpokenReplies.new);

class SpokenReplies extends Notifier<bool> {
  @override
  bool build() => ref.watch(settingsStoreProvider).spokenReplies;

  Future<void> set(bool on) async {
    await ref.read(settingsStoreProvider).setSpokenReplies(on);
    state = on;
  }
}

typedef VoiceOption = ({TtsVoice voice, VoiceAvailability availability});

/// Voices for the active source × assistant language, each with live
/// availability.
final voiceOptionsProvider = FutureProvider<List<VoiceOption>>((ref) async {
  final source = ref.watch(speechSourceProvider);
  final lang = ref.watch(assistantLanguageProvider);
  final speaker = ref.watch(ttsSpeakerProvider(source));
  final caps = await ref.watch(ttsCapabilitiesProvider.future);
  final speakerOk = await speaker.isAvailable();
  final voices = await speaker.voicesFor(lang.tag);

  VoiceAvailability avail(TtsVoice v) => switch (source) {
        TtsEngine.kokoro => VoiceAvailability.unsupported,
        TtsEngine.system =>
          speakerOk ? VoiceAvailability.ready : VoiceAvailability.unsupported,
        TtsEngine.edge => caps.availabilityOf(v),
      };

  return [for (final v in voices) (voice: v, availability: avail(v))];
});

/// Chosen reply voice for the active source + assistant language. Remembered
/// per (source, language).
final selectedVoiceProvider =
    NotifierProvider<SelectedVoice, TtsVoice>(SelectedVoice.new);

class SelectedVoice extends Notifier<TtsVoice> {
  @override
  TtsVoice build() {
    final source = ref.watch(speechSourceProvider);
    final lang = ref.watch(assistantLanguageProvider);
    final savedId =
        ref.watch(settingsStoreProvider).ttsVoiceId(source.name, lang.tag);

    final hit = voiceById(savedId);
    if (hit != null && hit.engine == source && hit.languageTag == lang.tag) {
      return hit;
    }
    if (source == TtsEngine.system) {
      return TtsVoice(
        id: savedId ?? '',
        label: savedId ?? 'System default',
        languageTag: lang.tag,
        engine: TtsEngine.system,
        gender: VoiceGender.neutral,
        isDefault: savedId == null,
      );
    }
    final catalogue = catalogueVoicesFor(lang.tag, source);
    return catalogue.isNotEmpty ? catalogue.first : defaultVoiceFor(lang.tag);
  }

  Future<void> select(TtsVoice voice) async {
    final source = ref.read(speechSourceProvider);
    final lang = ref.read(assistantLanguageProvider);
    await ref
        .read(settingsStoreProvider)
        .setTtsVoiceId(source.name, lang.tag, voice.id);
    state = voice;
    ref.read(consoleLogProvider).info('Voice: ${voice.id}');
  }
}

/// Current "test voice" sample line for the assistant language. [roll] moves to
/// a different one; the UI shows it and speaks it on tap.
final ttsTestPhraseProvider =
    NotifierProvider<TtsTestPhrase, String>(TtsTestPhrase.new);

class TtsTestPhrase extends Notifier<String> {
  final _rng = Random();
  int _index = 0;

  @override
  String build() {
    final list = testPhrasesFor(ref.watch(assistantLanguageProvider).iso6391);
    _index %= list.length;
    return list[_index];
  }

  void roll() {
    final list =
        testPhrasesFor(ref.read(assistantLanguageProvider).iso6391);
    if (list.length < 2) return;
    var next = _rng.nextInt(list.length);
    if (next == _index) next = (next + 1) % list.length;
    _index = next;
    state = list[_index];
  }
}

// ---------------------------------------------------------------------------
// Confirmation speech
// ---------------------------------------------------------------------------

final confirmationSpeakerProvider =
    Provider<ConfirmationSpeaker>((ref) => ConfirmationSpeaker(ref));

/// Speaks a phrase through the active speaker with the current voice + volume.
/// Fire-and-forget: failures are logged by the speaker, never thrown.
class ConfirmationSpeaker {
  ConfirmationSpeaker(this._ref);

  final Ref _ref;

  /// Mic stays muted this long after playback ends, to clear speaker decay /
  /// room reverb before listening resumes.
  static const _tail = Duration(milliseconds: 700);

  Future<void> speak(String phrase) async {
    if (phrase.trim().isEmpty) return;
    final speaker = _ref.read(activeTtsSpeakerProvider);
    if (!await speaker.isAvailable()) {
      _ref.read(consoleLogProvider).warning(
            'Reply voice (${speaker.engine.name}) unavailable — not spoken',
          );
      return;
    }
    final voice = _ref.read(selectedVoiceProvider);
    final volume = _ref.read(ttsVolumeProvider);
    final lang = _ref.read(assistantLanguageProvider);

    // Deafen the trigger loop while we talk, or A.V.A hears itself and the
    // reply becomes the next command.
    final listener = _ref.read(voiceListenerProvider);
    listener.mute();
    try {
      await speaker.speak(
        phrase,
        voiceId: voice.id,
        languageTag: lang.tag,
        volume: volume,
      );
    } finally {
      await Future<void>.delayed(_tail);
      listener.unmute();
    }
  }
}
