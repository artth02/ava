import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/audio/fake_tts_capability_service.dart';
import '../../core/audio/fake_tts_speaker.dart';
import '../../core/audio/kokoro_tts_speaker.dart';
import '../../core/audio/spoken_reply_player.dart';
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
// TTS: voice · volume · speaker. Kokoro is the only reply voice.
// ---------------------------------------------------------------------------

final ttsCapabilityServiceProvider = Provider<TtsCapabilityService>((ref) {
  final isDesktop =
      Platform.isWindows || Platform.isMacOS || Platform.isLinux;
  return isDesktop
      ? const DefaultTtsCapabilityService()
      : FakeTtsCapabilityService();
});

/// Whether the Kokoro model is installed. Invalidate to re-probe.
final ttsCapabilitiesProvider = FutureProvider<TtsCapabilities>(
  (ref) => ref.watch(ttsCapabilityServiceProvider).probe(),
);

/// The reply voice: Kokoro (offline, in-process). Off-desktop, a
/// [FakeTtsSpeaker].
final ttsSpeakerProvider = Provider<TtsSpeaker>((ref) {
  final isDesktop =
      Platform.isWindows || Platform.isMacOS || Platform.isLinux;
  if (!isDesktop) return FakeTtsSpeaker();

  final speaker = KokoroTtsSpeaker(
    log: ref.watch(consoleLogProvider),
    modelDir: ref.read(ttsCapabilityServiceProvider).kokoroModelDir,
  );
  ref.onDispose(speaker.dispose);
  return speaker;
});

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
/// Persisted.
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
/// Persisted.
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

/// The reply voices, each with live availability.
final voiceOptionsProvider = FutureProvider<List<VoiceOption>>((ref) async {
  final speaker = ref.watch(ttsSpeakerProvider);
  final caps = await ref.watch(ttsCapabilitiesProvider.future);
  final voices = await speaker.voicesFor(kSpeechLanguageTag);
  return [for (final v in voices) (voice: v, availability: caps.availabilityOf(v))];
});

/// The chosen reply voice. Persisted; the catalogue default until picked.
final selectedVoiceProvider =
    NotifierProvider<SelectedVoice, TtsVoice>(SelectedVoice.new);

class SelectedVoice extends Notifier<TtsVoice> {
  @override
  TtsVoice build() =>
      voiceById(ref.watch(settingsStoreProvider).ttsVoiceId) ?? defaultVoice();

  Future<void> select(TtsVoice voice) async {
    await ref.read(settingsStoreProvider).setTtsVoiceId(voice.id);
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

/// Speaks A.V.A's replies (command confirmations and answers) through the
/// speaker with the current voice + volume. Fire-and-forget: failures are
/// logged by the speaker, never thrown.
///
/// One reply at a time: a new one stops the one still speaking and waits for
/// it to wind down (its capture pause undone) before starting, so two never
/// talk over each other and the listener's pause/resume stay in order.
class ConfirmationSpeaker {
  ConfirmationSpeaker(this._ref);

  final Ref _ref;
  Future<void>? _speaking;

  Future<void> speak(String phrase) async {
    if (phrase.trim().isEmpty) return;
    final previous = _speaking;
    final done = Completer<void>();
    _speaking = done.future;
    try {
      if (previous != null) {
        await _ref.read(ttsSpeakerProvider).stop();
        await previous;
      }
      // Torn down meanwhile, or a newer reply arrived while this one waited
      // (it wins): nothing to say.
      if (!_ref.mounted || _speaking != done.future) return;
      await _speak(phrase);
    } finally {
      done.complete();
      if (_speaking == done.future) _speaking = null;
    }
  }

  Future<void> _speak(String phrase) async {
    final speaker = _ref.read(ttsSpeakerProvider);
    final available = await speaker.isAvailable();
    if (!_ref.mounted) return; // torn down while checking
    if (!available) {
      _ref.read(consoleLogProvider).warning(
            'Reply voice (Kokoro) unavailable — not spoken',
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
        // The voice's own tag (en-GB for a British voice): the accent it
        // speaks in.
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
