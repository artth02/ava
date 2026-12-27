import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';

import '../../domain/entities/tts_voice.dart';
import '../../domain/tts_voice_catalog.dart';
import '../logging/console_log.dart';
import 'pitch_shift.dart';
import 'qwen_server_manager.dart';
import 'speech_segments.dart';
import 'tts_speaker.dart';
import 'wav_decoder.dart';
import 'wav_encoder.dart';

/// Plays a WAV held in memory at [volume] (0..1); completes when it ends.
typedef QwenPlayback = Future<void> Function(Uint8List wav, double volume);

/// Qwen3-TTS reply voice: the cloned voice of the catalogue's Qwen entry,
/// spoken by a resident `tts-server` ([QwenServerManager]). Sentence by
/// sentence, like [KokoroTtsSpeaker]: each one plays as soon as it is ready
/// while the next is synthesised, with our own pause after it.
///
/// The clone takes no instruction: how a line is said (calm, worried, sharp)
/// follows from how it is written, which is the persona pack's job. The speed
/// setting only scales the pauses (the model has no pace control); the pitch
/// setting resamples, as for Kokoro. Any failure logs and returns silently.
class QwenTtsSpeaker implements TtsSpeaker {
  QwenTtsSpeaker({
    required this.manager,
    required this.installed,
    this.log,
    QwenPlayback? playback,
    int Function()? nextSeed,
  })  : _playback = playback,
        _nextSeed = nextSeed ?? _randomSeed;

  final QwenServerManager manager;

  /// Whether the program and both models are on disk right now.
  final Future<bool> Function() installed;
  final ConsoleLog? log;
  final QwenPlayback? _playback;
  final int Function() _nextSeed;
  AudioPlayer? _lazyPlayer;

  static final _rng = math.Random();
  // A new take each time, as a person never says a line twice the same way.
  static int _randomSeed() => 1 + _rng.nextInt(1 << 20);

  AudioPlayer get _player => _lazyPlayer ??= AudioPlayer();

  int _stopGen = 0;
  Completer<void>? _stopSignal;
  double _volume = 1;

  @override
  Future<bool> isAvailable() => installed();

  @override
  Future<List<TtsVoice>> voicesFor(String languageTag) async => [
        for (final v in kTtsVoiceCatalog)
          if (v.engine == TtsEngine.qwen && sameLanguage(v.languageTag, languageTag)) v,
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
    final status = await manager.ensureRunning();
    if (gen != _stopGen) return; // stopped while the model loaded
    if (status != QwenServerStatus.ready) return; // logged by the manager

    final wantedSpeed = speed.clamp(kTtsSpeedMin, kTtsSpeedMax);
    final shift = pitch.clamp(kTtsPitchMin, kTtsPitchMax);
    final segments = splitForSpeech(text);
    _volume = volume.clamp(0.0, 1.0);

    Future<Uint8List?> render(SpeechSegment segment) async {
      try {
        final wav = await manager.synthesize(segment.text, seed: _nextSeed());
        final audio = decodeWav16(wav);
        if (audio.samples.isEmpty) return Uint8List(0);
        final samples = joinWithPauses(
          [(shiftPitch(audio.samples, shift), segment.pauseAfter)],
          sampleRate: audio.sampleRate,
          speed: wantedSpeed,
        );
        return encodeWav16(samples, audio.sampleRate);
      } catch (e) {
        log?.warning('Qwen synth failed: $e');
        return null;
      }
    }

    var started = false;
    Future<Uint8List?>? next = segments.isEmpty ? null : render(segments.first);
    for (var i = 0; i < segments.length; i++) {
      final wav = await next!;
      if (gen != _stopGen) return;
      if (wav == null) return;
      next = i + 1 < segments.length ? render(segments[i + 1]) : null;
      if (wav.isEmpty) continue;
      try {
        await _play(wav, started ? null : onStart);
      } catch (e) {
        log?.warning('Qwen playback failed: $e');
        return;
      }
      started = true;
      if (gen != _stopGen) return;
    }
    if (!started) log?.warning('Qwen returned no audio');
  }

  Future<void> _play(Uint8List wav, void Function()? onStart) async {
    final custom = _playback;
    if (custom != null) {
      onStart?.call();
      return custom(wav, _volume);
    }
    final stopped = _stopSignal = Completer<void>();
    await _player.stop();
    await _player.play(BytesSource(wav, mimeType: 'audio/wav'), volume: _volume);
    if (stopped.isCompleted) {
      await _player.stop();
      return;
    }
    onStart?.call();
    await Future.any([_player.onPlayerComplete.first, stopped.future])
        .timeout(const Duration(seconds: 30), onTimeout: () {});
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
      await _lazyPlayer?.setVolume(_volume);
    } catch (_) {}
  }

  @override
  Future<void> dispose() async {
    _stopGen++;
    try {
      await manager.dispose();
    } catch (_) {}
    try {
      await _lazyPlayer?.dispose();
    } catch (_) {}
  }
}
