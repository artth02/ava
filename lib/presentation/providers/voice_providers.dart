import 'dart:io';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/audio/edge_tts_speaker.dart';
import '../../core/audio/fake_tts_capability_service.dart';
import '../../core/audio/fake_tts_speaker.dart';
import '../../core/audio/kokoro_tts_speaker.dart';
import '../../core/audio/spoken_reply_player.dart';
import '../../core/audio/system_tts_speaker.dart';
import '../../core/audio/tts_capability_service.dart';
import '../../core/audio/tts_speaker.dart';
import '../../domain/entities/tts_voice.dart';
import '../../domain/tts_test_phrases.dart';
import '../../domain/tts_voice_catalog.dart';
import 'app_providers.dart';
import 'ava_state_provider.dart';
import 'listening_providers.dart';

/// A.V.A speaks English only.
const String kSpeechLanguageTag = 'en-US';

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
    TtsEngine.kokoro => KokoroTtsSpeaker(
        log: log,
        modelDir: ref.read(ttsCapabilityServiceProvider).kokoroModelDir,
      ),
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

/// Reply speech speed, a multiplier on the voice's natural pace (1 = as trained).
/// Persisted; only Kokoro can change its pace, the other engines ignore it.
final ttsSpeedProvider = NotifierProvider<TtsSpeed, double>(TtsSpeed.new);

class TtsSpeed extends Notifier<double> {
  @override
  double build() => ref.watch(settingsStoreProvider).ttsSpeed;

  Future<void> set(double v) async {
    final clamped = v.clamp(kTtsSpeedMin, kTtsSpeedMax);
    await ref.read(settingsStoreProvider).setTtsSpeed(clamped);
    state = clamped;
  }
}

/// Reply pitch shift in semitones (0 = the voice as trained; negative is deeper).
/// Persisted; only Kokoro applies it, the other engines ignore it.
final ttsPitchProvider = NotifierProvider<TtsPitch, double>(TtsPitch.new);

class TtsPitch extends Notifier<double> {
  @override
  double build() => ref.watch(settingsStoreProvider).ttsPitch;

  Future<void> set(double v) async {
    final clamped = v.clamp(kTtsPitchMin, kTtsPitchMax);
    await ref.read(settingsStoreProvider).setTtsPitch(clamped);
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

/// Barge-in can only work where `record`'s capture survives audio output: on
/// macOS opening the output tears the capture tap down (see
/// `RecordMicrophoneService`), so there replies always close capture.
final bargeInSupportedProvider = Provider<bool>((ref) => Platform.isWindows);

/// Whether the pilot can talk over A.V.A's spoken reply to cut it off. The
/// persisted switch, honoured only where [bargeInSupportedProvider] says so.
/// Off by default.
final bargeInProvider = NotifierProvider<BargeIn, bool>(BargeIn.new);

class BargeIn extends Notifier<bool> {
  @override
  bool build() =>
      ref.watch(bargeInSupportedProvider) &&
      ref.watch(settingsStoreProvider).bargeIn;

  Future<void> set(bool on) async {
    await ref.read(settingsStoreProvider).setBargeIn(on);
    state = on && ref.read(bargeInSupportedProvider);
    ref.read(consoleLogProvider).info('Barge-in: ${on ? 'on' : 'off'}');
  }
}

typedef VoiceOption =({TtsVoice voice, VoiceAvailability availability});

/// Voices for the active source, each with live availability.
final voiceOptionsProvider = FutureProvider<List<VoiceOption>>((ref) async {
  final source = ref.watch(speechSourceProvider);
  final speaker = ref.watch(ttsSpeakerProvider(source));
  final caps = await ref.watch(ttsCapabilitiesProvider.future);
  final speakerOk = await speaker.isAvailable();
  final voices = await speaker.voicesFor(kSpeechLanguageTag);

  VoiceAvailability avail(TtsVoice v) => switch (source) {
        TtsEngine.kokoro => caps.availabilityOf(v),
        TtsEngine.system =>
          speakerOk ? VoiceAvailability.ready : VoiceAvailability.unsupported,
        TtsEngine.edge => caps.availabilityOf(v),
      };

  return [for (final v in voices) (voice: v, availability: avail(v))];
});

/// Chosen reply voice for the active source. Remembered per source.
final selectedVoiceProvider =
    NotifierProvider<SelectedVoice, TtsVoice>(SelectedVoice.new);

class SelectedVoice extends Notifier<TtsVoice> {
  @override
  TtsVoice build() {
    final source = ref.watch(speechSourceProvider);
    final savedId = ref.watch(settingsStoreProvider).ttsVoiceId(source.name);

    final hit = voiceById(savedId);
    if (hit != null && hit.engine == source) return hit;

    if (source == TtsEngine.system) {
      return TtsVoice(
        id: savedId ?? '',
        label: savedId ?? 'System default',
        languageTag: kSpeechLanguageTag,
        engine: TtsEngine.system,
        gender: VoiceGender.neutral,
        isDefault: savedId == null,
      );
    }
    final catalogue = catalogueVoicesFor(source);
    return catalogue.isNotEmpty ? catalogue.first : defaultVoice();
  }

  Future<void> select(TtsVoice voice) async {
    final source = ref.read(speechSourceProvider);
    await ref.read(settingsStoreProvider).setTtsVoiceId(source.name, voice.id);
    state = voice;
    ref.read(consoleLogProvider).info('Voice: ${voice.id}');
  }
}

/// Current "test voice" sample line. [roll] moves to a different one; the UI
/// shows it and speaks it on tap.
final ttsTestPhraseProvider =
    NotifierProvider<TtsTestPhrase, String>(TtsTestPhrase.new);

class TtsTestPhrase extends Notifier<String> {
  final _rng = Random();
  int _index = 0;

  @override
  String build() {
    _index %= kTtsTestPhrases.length;
    return kTtsTestPhrases[_index];
  }

  void roll() {
    if (kTtsTestPhrases.length < 2) return;
    var next = _rng.nextInt(kTtsTestPhrases.length);
    if (next == _index) next = (next + 1) % kTtsTestPhrases.length;
    _index = next;
    state = kTtsTestPhrases[_index];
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
    final speed = _ref.read(ttsSpeedProvider);
    final pitch = _ref.read(ttsPitchProvider);

    // By default capture closes entirely while we talk: on macOS the audio
    // output would drop the `record` stream anyway, and this also removes the
    // self-hearing path (A.V.A transcribing its own reply into the next
    // command). With barge-in on (Windows only) it stays open behind a gate,
    // so the pilot can talk over the reply.
    // Talked over, the reply only ducks; it stops for words that matter
    // ("stop", the call word, a question A.V.A would answer), not for noise
    // or someone else talking.
    final runner = _ref.read(commandRunnerProvider.notifier);
    final player = SpokenReplyPlayer(
      listener: _ref.read(voiceListenerProvider),
      log: _ref.read(consoleLogProvider),
      interrupts: runner.interruptsSpokenReply,
    );
    await player.play(
      speaker,
      (
        text: phrase,
        voiceId: voice.id,
        // The voice's own tag (en-GB for a British voice), so Edge is asked in
        // the accent it is about to speak.
        languageTag: voice.languageTag,
        volume: volume,
        speed: speed,
        pitch: pitch,
      ),
      bargeIn: _ref.read(bargeInProvider),
      // _ref.mounted: this provider can be disposed mid-playback (container
      // teardown, pipeline rebuild) — reading it after that async gap would
      // throw rather than just being a no-op.
      onSpeaking: (on) {
        if (_ref.mounted) _ref.read(isSpeakingProvider.notifier).state = on;
      },
    );
  }
}
