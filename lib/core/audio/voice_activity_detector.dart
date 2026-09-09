import 'dart:typed_data';

import 'pcm.dart';

/// Energy-gated utterance segmenter for continuous listening.
///
/// Feed it the raw PCM16LE mic stream via [add]; it returns completed
/// utterances (each a self-contained PCM16LE buffer) once it hears speech
/// followed by [silenceHangover] of quiet. Hysteresis ([startThreshold] >
/// [endThreshold]) plus a [preRoll] keeps word onsets from being clipped.
///
/// Noise rejection, cheap and no ML:
///  - an **adaptive floor** tracks background level while idle; the open gate is
///    `max(startThreshold, floor * [noiseMargin])`, so a steady fan / hiss /
///    game rumble raises the bar instead of triggering;
///  - an **onset debounce** ([onsetFrames]) ignores single-frame transients
///    (key clicks, mouse, pops);
///  - a **voiced-ratio** check ([minVoicedRatio]) drops segments that were
///    mostly silence around one loud blip.
///
/// Thresholds are RMS on the 0..1 scale.
class VoiceActivityDetector {
  /// RMS (0..1) a frame must reach to open an utterance. The meter in the
  /// microphone settings draws its "trigger" line here.
  static const double kDefaultStartThreshold = 0.009;

  /// RMS a frame must stay under (for [silenceHangover]) to close an utterance.
  static const double kDefaultEndThreshold = 0.005;

  /// Silence after speech before an utterance is considered finished. Lower =
  /// snappier commands, higher = more tolerant of mid-sentence pauses.
  static const Duration kDefaultSilenceHangover = Duration(milliseconds: 380);

  /// Idle background level must be multiplied by this to clear the open gate.
  /// Higher = more aggressive noise rejection (needs louder / clearer speech).
  static const double kDefaultNoiseMargin = 2.6;

  VoiceActivityDetector({
    this.sampleRate = 16000,
    this.frame = const Duration(milliseconds: 30),
    this.silenceHangover = kDefaultSilenceHangover,
    this.minUtterance = const Duration(milliseconds: 300),
    this.maxUtterance = const Duration(seconds: 15),
    this.preRoll = const Duration(milliseconds: 240),
    this.startThreshold = kDefaultStartThreshold,
    this.endThreshold = kDefaultEndThreshold,
    this.noiseMargin = kDefaultNoiseMargin,
    this.onsetFrames = 3,
    this.minVoicedRatio = 0.28,
  })  : _frameBytes = (sampleRate * frame.inMilliseconds ~/ 1000) * 2,
        _preRollFrames = preRoll.inMilliseconds ~/ frame.inMilliseconds,
        _hangoverFrames = silenceHangover.inMilliseconds ~/ frame.inMilliseconds,
        _minFrames = minUtterance.inMilliseconds ~/ frame.inMilliseconds,
        _maxFrames = maxUtterance.inMilliseconds ~/ frame.inMilliseconds;

  final int sampleRate;
  final Duration frame;
  final Duration silenceHangover;
  final Duration minUtterance;
  final Duration maxUtterance;
  final Duration preRoll;
  final double startThreshold;
  final double endThreshold;
  final double noiseMargin;
  final int onsetFrames;
  final double minVoicedRatio;

  final int _frameBytes;
  final int _preRollFrames;
  final int _hangoverFrames;
  final int _minFrames;
  final int _maxFrames;

  final _pending = BytesBuilder(copy: false);
  final List<Uint8List> _preRollBuf = [];
  final List<Uint8List> _utterance = [];
  bool _speaking = false;
  int _silenceRun = 0;
  int _voicedFrames = 0;
  int _onsetRun = 0;
  double _noiseFloor = 0;

  bool get isSpeaking => _speaking;

  /// Current adaptive open gate (RMS 0..1) — what the settings meter draws as
  /// the trigger line.
  double get openThreshold => _openThreshold;
  double get _openThreshold {
    final adaptive = _noiseFloor * noiseMargin;
    return adaptive > startThreshold ? adaptive : startThreshold;
  }

  double get _closeThreshold {
    final adaptive = _noiseFloor * (noiseMargin * 0.55);
    return adaptive > endThreshold ? adaptive : endThreshold;
  }

  /// Consume [pcm]; returns any utterances that completed within this chunk.
  List<Uint8List> add(Uint8List pcm) {
    _pending.add(pcm);
    final done = <Uint8List>[];
    while (_pending.length >= _frameBytes) {
      final all = _pending.takeBytes();
      final frameBytes = Uint8List.sublistView(all, 0, _frameBytes);
      if (all.length > _frameBytes) {
        _pending.add(Uint8List.sublistView(all, _frameBytes));
      }
      final u = _processFrame(frameBytes);
      if (u != null) done.add(u);
    }
    return done;
  }

  /// End of stream: emit an in-progress utterance if it has enough voiced audio.
  Uint8List? flush() {
    final u = (_speaking && _emittable()) ? _join(_utterance) : null;
    _reset();
    return u;
  }

  Uint8List? _processFrame(Uint8List frameBytes) {
    final rms = pcm16Rms(frameBytes);

    if (!_speaking) {
      _preRollBuf.add(frameBytes);
      if (_preRollBuf.length > _preRollFrames) _preRollBuf.removeAt(0);

      if (rms >= _openThreshold) {
        _onsetRun++;
      } else {
        _onsetRun = 0;
        // Only quiet frames feed the noise-floor estimate, so speech can't
        // drag the gate up after itself. Fast attack, slow release.
        _noiseFloor = _noiseFloor == 0
            ? rms
            : (rms > _noiseFloor
                ? _noiseFloor * 0.9 + rms * 0.1
                : _noiseFloor * 0.98 + rms * 0.02);
      }

      if (_onsetRun >= onsetFrames) {
        _speaking = true;
        _silenceRun = 0;
        _voicedFrames = _onsetRun;
        _onsetRun = 0;
        _utterance
          ..clear()
          ..addAll(_preRollBuf);
        _preRollBuf.clear();
      }
      return null;
    }

    _utterance.add(frameBytes);
    if (rms < _closeThreshold) {
      _silenceRun++;
    } else {
      _silenceRun = 0;
      _voicedFrames++;
    }

    final ended = _silenceRun >= _hangoverFrames;
    final tooLong = _utterance.length >= _maxFrames;
    if (ended || tooLong) {
      final u = _emittable() ? _join(_utterance) : null;
      _reset();
      return u;
    }
    return null;
  }

  /// Enough sustained voice, and not just a loud transient in a sea of quiet.
  bool _emittable() =>
      _voicedFrames >= _minFrames &&
      _voicedFrames >= _utterance.length * minVoicedRatio;

  Uint8List _join(List<Uint8List> frames) {
    final bb = BytesBuilder(copy: false);
    for (final f in frames) {
      bb.add(f);
    }
    return bb.toBytes();
  }

  void _reset() {
    _speaking = false;
    _silenceRun = 0;
    _voicedFrames = 0;
    _onsetRun = 0;
    // _noiseFloor is intentionally kept — it's a property of the room, not the
    // utterance.
    _utterance.clear();
    _preRollBuf.clear();
  }
}
