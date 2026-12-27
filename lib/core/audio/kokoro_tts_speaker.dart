import 'dart:async';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';

import '../../domain/entities/tts_voice.dart';
import '../../domain/tts_voice_catalog.dart';
import '../logging/console_log.dart';
import 'intonation.dart';
import 'kokoro_speakers.dart';
import 'kokoro_synth.dart';
import 'kokoro_worker.dart';
import 'pitch_shift.dart';
import 'speech_segments.dart';
import 'tts_speaker.dart';
import 'wav_encoder.dart';

/// Loads the model into a synthesiser for one [accent] (the real one spawns a
/// worker isolate).
typedef KokoroSynthFactory = Future<KokoroSynth> Function(
    KokoroModelFiles files, KokoroAccent accent);

/// Plays a WAV file held in memory at [volume] (0..1); completes when it ends.
typedef WavPlayback = Future<void> Function(Uint8List wav, double volume);

/// Offline Kokoro-TTS through sherpa-onnx. The model folder is
/// `<app-support>/kokoro/` (downloaded from Voice settings); the model loads on the
/// first reply and stays loaded. Any failure logs and returns silently, like the
/// other speakers.
class KokoroTtsSpeaker implements TtsSpeaker {
  KokoroTtsSpeaker({
    required this.modelDir,
    this.log,
    KokoroSynthFactory? synthFactory,
    WavPlayback? playback,
  })  : _synthFactory = synthFactory ?? _spawnReal,
        _playback = playback;

  /// Where the model lives (resolved lazily: it needs the platform channel).
  final Future<String> Function() modelDir;
  final ConsoleLog? log;
  final KokoroSynthFactory _synthFactory;
  final WavPlayback? _playback;
  AudioPlayer? _lazyPlayer;

  // Created on first use — constructing an AudioPlayer touches a plugin channel.
  AudioPlayer get _player => _lazyPlayer ??= AudioPlayer();

  static Future<KokoroSynth> _spawnReal(
          KokoroModelFiles files, KokoroAccent accent) =>
      SherpaKokoroSynth.spawn(files, accent);

  Future<void> _play(Uint8List wav, double volume, void Function()? onStart) async {
    final custom = _playback;
    if (custom != null) {
      onStart?.call();
      return custom(wav, volume);
    }
    final stopped = _stopSignal = Completer<void>();
    await _player.stop();
    await _player.play(BytesSource(wav, mimeType: 'audio/wav'), volume: volume);
    if (stopped.isCompleted) {
      await _player.stop(); // [stop] landed while the player was starting
      return;
    }
    onStart?.call();
    // `onPlayerComplete` never fires for a stopped player: [stop] ends the wait.
    await Future.any([_player.onPlayerComplete.first, stopped.future])
        .timeout(const Duration(seconds: 20), onTimeout: () {});
  }

  /// Bumped by [stop]: a [speak] that started before it plays nothing.
  int _stopGen = 0;
  Completer<void>? _stopSignal;

  /// A reply is a few words; anything slower than this is a stuck synthesiser.
  static const _synthTimeout = Duration(seconds: 30);

  // One loaded model at a time, for the accent of the voice last used: the
  // pronunciation dictionary is fixed when the model loads, and a second copy of
  // the ~325 MB model just to keep both accents warm is not worth the memory.
  Future<KokoroSynth?>? _starting;
  KokoroAccent? _accent;
  bool _disposed = false;

  @override
  Future<bool> isAvailable() async => (await _files()) != null;

  Future<KokoroModelFiles?> _files() async {
    try {
      return KokoroModelFiles.locate(await modelDir());
    } catch (e) {
      log?.warning('Kokoro model lookup failed: $e');
      return null;
    }
  }

  @override
  Future<List<TtsVoice>> voicesFor(String languageTag) async => [
        for (final v in kTtsVoiceCatalog)
          if (v.engine == TtsEngine.kokoro && sameLanguage(v.languageTag, languageTag))
            v,
      ];

  @override
  Future<void> speak(
    String text, {
    required String voiceId,
    required String languageTag,
    required double volume,
    double speed = 1.0,
    double pitch = 0.0,
    void Function()? onStart,
  }) async {
    final gen = _stopGen;
    final sid = kKokoroSpeakerIds[voiceId];
    if (sid == null) {
      log?.warning('Kokoro voice "$voiceId" is not in the speaker table');
      return;
    }
    final synth = await _synthFor(kokoroAccentOf(voiceId));
    if (synth == null) return;

    // Pitch is a resample (see [shiftPitch]), which also changes the length by
    // 1 / ratio. Asking the model for `speed / ratio` up front cancels that (a
    // deeper voice is generated a little faster, then stretched back), so pitch
    // never changes how fast the voice talks — only the speed setting does.
    final wantedSpeed = speed.clamp(kTtsSpeedMin, kTtsSpeedMax);
    final shift = pitch.clamp(kTtsPitchMin, kTtsPitchMax);
    final generateAt = (wantedSpeed / pitchRatio(shift)).clamp(0.25, 3.0);

    // One sentence at a time: given several at once Kokoro runs them together
    // with almost no gap at a full stop. Alone, each also ends on its own
    // intonation, and the pause after it is ours ([splitForSpeech]). Each
    // sentence plays as soon as it is ready while the next one is
    // synthesised, so a long answer starts after its first sentence, not
    // after all of them.
    final segments = splitForSpeech(text);
    _volume = volume.clamp(0.0, 1.0);
    Future<Uint8List?> render(SpeechSegment segment) async {
      final SynthAudio audio;
      try {
        audio = await synth
            .synthesize(segment.text, sid: sid, speed: generateAt)
            .timeout(_synthTimeout);
      } catch (e) {
        log?.warning('Kokoro synth failed: $e');
        return null;
      }
      if (audio.isEmpty) return Uint8List(0);
      final samples = joinWithPauses(
        [
          (
            shiftPitch(
              // Kokoro ends a question falling; a yes/no one should rise.
              segment.rises
                  ? riseAtEnd(audio.samples, audio.sampleRate)
                  : audio.samples,
              shift,
            ),
            segment.pauseAfter,
          ),
        ],
        sampleRate: audio.sampleRate,
        speed: wantedSpeed,
      );
      return encodeWav16(samples, audio.sampleRate);
    }

    var started = false;
    Future<Uint8List?>? next = segments.isEmpty ? null : render(segments.first);
    for (var i = 0; i < segments.length; i++) {
      final wav = await next!;
      if (gen != _stopGen) return; // stopped while synthesising
      if (wav == null) return; // synth failed: logged
      next = i + 1 < segments.length ? render(segments[i + 1]) : null;
      if (wav.isEmpty) continue;
      try {
        await _play(wav, _volume, started ? null : onStart);
      } catch (e) {
        log?.warning('Kokoro playback failed: $e');
        return;
      }
      started = true;
      if (gen != _stopGen) return; // stopped while playing
    }
    if (!started) log?.warning('Kokoro returned no audio');
  }

  /// The volume of the reply being spoken, kept across its sentences: a
  /// [setVolume] (ducked under the pilot's voice) must not be undone by the
  /// next sentence starting.
  double _volume = 1;

  /// The loaded model for [accent]: reused while the accent stays the same, and
  /// swapped (the old one released first) when the player picks a voice of the
  /// other accent.
  Future<KokoroSynth?> _synthFor(KokoroAccent accent) async {
    if (_accent != null && _accent != accent) {
      final old = _starting;
      _starting = null;
      try {
        await (await old)?.dispose();
      } catch (_) {/* being replaced anyway */}
    }
    _accent = accent;
    return _starting ??= _start(accent);
  }

  /// Loads the model once per accent; a failure is logged and leaves the speaker
  /// unavailable for this run rather than retrying a model that will not load.
  Future<KokoroSynth?> _start(KokoroAccent accent) async {
    final files = await _files();
    if (files == null) {
      _starting = null; // installed later? look again on the next reply
      log?.warning('Kokoro model not installed — no speech emitted');
      return null;
    }
    try {
      final synth = await _synthFactory(files, accent);
      if (_disposed) {
        await synth.dispose();
        return null;
      }
      log?.info('Kokoro ready');
      return synth;
    } catch (e) {
      log?.warning('Kokoro unavailable: $e');
      return null;
    }
  }

  @override
  Future<void> stop() async {
    _stopGen++;
    final signal = _stopSignal;
    if (signal != null && !signal.isCompleted) signal.complete();
    try {
      await _lazyPlayer?.stop();
    } catch (_) {}
  }

  @override
  Future<void> setVolume(double volume) async {
    _volume = volume.clamp(0.0, 1.0);
    try {
      await _lazyPlayer?.setVolume(volume.clamp(0.0, 1.0));
    } catch (_) {}
  }

  @override
  Future<void> dispose() async {
    _disposed = true;
    try {
      await (await _starting)?.dispose();
    } catch (_) {}
    try {
      await _lazyPlayer?.dispose();
    } catch (_) {}
  }
}
