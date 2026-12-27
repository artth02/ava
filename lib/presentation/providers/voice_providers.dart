import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/legacy.dart' show StateProvider;

import '../../core/audio/fake_tts_capability_service.dart';
import '../../core/audio/fake_tts_speaker.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../../core/audio/engine_tts_speaker.dart';
import '../../core/audio/kokoro_tts_speaker.dart';
import '../../core/audio/qwen_files.dart';
import '../../core/audio/qwen_server_manager.dart';
import '../../core/audio/qwen_tts_speaker.dart';
import '../../core/audio/spoken_reply_player.dart';
import '../../core/audio/tts_capability_service.dart';
import '../../core/audio/tts_speaker.dart';
import '../../domain/entities/tts_voice.dart';
import '../../domain/tts_test_phrases.dart';
import '../../domain/tts_voice_catalog.dart';
import 'app_providers.dart';
import 'ava_state_provider.dart';
import 'chat_providers.dart';
import '../../game/domain/persona/persona_pack.dart' show PersonaVoiceTuning;
import 'listening_providers.dart';
import 'persona_providers.dart';

/// The clip the Qwen voice is cloned from and the words in it, said by the
/// voice (made once with Qwen3-TTS VoiceDesign): `assets/game/voices/`.
const String kQwenReferenceAsset = 'assets/game/voices/thursday_ref.wav';
const String kQwenReferenceText =
    'Hull at fifty five percent, boss. I would stop doing that.';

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

/// The reply voice: Kokoro (offline, in-process), plus on Windows the Qwen
/// cloned voice (a resident `tts-server`), each line going to the engine that
/// owns the chosen voice. Off-desktop, a [FakeTtsSpeaker].
final ttsSpeakerProvider = Provider<TtsSpeaker>((ref) {
  final isDesktop =
      Platform.isWindows || Platform.isMacOS || Platform.isLinux;
  if (!isDesktop) return FakeTtsSpeaker();

  final log = ref.watch(consoleLogProvider);
  final caps = ref.read(ttsCapabilityServiceProvider);
  final kokoro = KokoroTtsSpeaker(log: log, modelDir: caps.kokoroModelDir);
  final qwen = Platform.isWindows ? ref.watch(qwenTtsSpeakerProvider) : null;
  final speaker = EngineTtsSpeaker(kokoro: kokoro, qwen: qwen);
  // The Qwen speaker is owned by its own provider (the app's shutdown reaches
  // its server through it).
  ref.onDispose(kokoro.dispose);
  return speaker;
});

/// The resident Qwen voice server, built without starting anything: the
/// process starts with the first line it has to say.
final qwenServerManagerProvider = Provider<QwenServerManager>((ref) {
  final caps = ref.read(ttsCapabilityServiceProvider);
  final manager = QwenServerManager(
    log: ref.watch(consoleLogProvider),
    processJob: ref.watch(processJobProvider),
    files: () async => QwenFiles.locate(await caps.appSupportDir()),
    reference: () async => QwenReference(
      name: kQwenThursdayVoiceId,
      wav: (await rootBundle.load(kQwenReferenceAsset)).buffer.asUint8List(),
      text: kQwenReferenceText,
    ),
  );
  ref.onDispose(() => unawaited(manager.dispose()));
  return manager;
});

final qwenTtsSpeakerProvider = Provider<QwenTtsSpeaker>((ref) {
  final caps = ref.read(ttsCapabilityServiceProvider);
  final speaker = QwenTtsSpeaker(
    manager: ref.watch(qwenServerManagerProvider),
    log: ref.watch(consoleLogProvider),
    installed: () async => QwenFiles.locate(await caps.appSupportDir()) != null,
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

/// The reply being said, or being got ready: [message] is its chat balloon or
/// command card (null for a test phrase), [sounding] once sound comes out.
typedef SpokenReply = ({ChatMessage? message, bool sounding});

/// What [ConfirmationSpeaker] is saying; null while it says nothing.
final spokenReplyProvider = StateProvider<SpokenReply?>((ref) => null);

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

  /// The newest thing asked of this: an older reply is no longer wanted.
  int _newest = 0;

  /// Says [phrase]; [of] is the message it belongs to, so that message can
  /// show it playing.
  Future<void> speak(String phrase, {ChatMessage? of}) async {
    if (phrase.trim().isEmpty) return;
    final turn = ++_newest;
    bool wanted() => _ref.mounted && turn == _newest;
    final previous = _speaking;
    final done = Completer<void>();
    _speaking = done.future;
    _show((message: of, sounding: false));
    try {
      if (previous != null) {
        await _ref.read(ttsSpeakerProvider).stop();
        await previous;
      }
      // Torn down meanwhile, stopped, or a newer reply arrived while this one
      // waited (it wins): nothing to say.
      if (!wanted()) return;
      await _speak(phrase, of, wanted);
    } finally {
      done.complete();
      if (_speaking == done.future) _speaking = null;
      if (wanted()) _show(null);
    }
  }

  /// The pilot's Stop: cuts off what is being said and drops what waits.
  Future<void> stop() async {
    _newest++;
    _show(null);
    _ref.read(isSpeakingProvider.notifier).state = false;
    await _ref.read(ttsSpeakerProvider).stop();
  }

  void _show(SpokenReply? reply) {
    if (_ref.mounted) _ref.read(spokenReplyProvider.notifier).state = reply;
  }

  Future<void> _speak(String phrase, ChatMessage? of, bool Function() wanted) async {
    final speaker = _ref.read(ttsSpeakerProvider);
    final voice = _ref.read(selectedVoiceProvider);
    final available = await canSpeakWith(speaker, voice.id);
    if (!wanted()) return; // replaced, stopped or torn down while checking
    if (!available) {
      _ref.read(consoleLogProvider).warning(
            'Reply voice (${voice.engine.name}) unavailable — not spoken',
          );
      return;
    }
    final volume = _ref.read(ttsVolumeProvider);
    // A persona tunes the voice a little on top of the pilot's own settings
    // (the voice itself stays the pilot's pick).
    // The tuning was set by ear on Kokoro's voice: a cloned Qwen voice is
    // already the persona's own and is left as it is.
    final tuning = voice.engine == TtsEngine.kokoro
        ? _ref.read(personaProvider)?.pack.voice ?? const PersonaVoiceTuning()
        : const PersonaVoiceTuning();
    final speed = (_ref.read(ttsSpeedProvider) * tuning.speed).clamp(kTtsSpeedMin, kTtsSpeedMax).toDouble();
    final pitch = (_ref.read(ttsPitchProvider) + tuning.pitch).clamp(kTtsPitchMin, kTtsPitchMax).toDouble();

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
      cancelled: () => !wanted(),
      onSound: () {
        if (wanted()) _show((message: of, sounding: true));
      },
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
        if (_ref.mounted) _ref.read(isSpeakingProvider.notifier).state = on && wanted();
      },
    );
  }
}
