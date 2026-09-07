import 'dart:typed_data';

import 'pcm.dart';

/// Energy-gated utterance segmenter for continuous listening.
///
/// Feed it the raw PCM16LE mic stream via [add]; it returns completed
/// utterances (each a self-contained PCM16LE buffer) once it hears speech
/// followed by [silenceHangover] of quiet. Hysteresis ([startThreshold] >
/// [endThreshold]) plus a [preRoll] keeps word onsets from being clipped.
///
/// Deliberately simple — no ML VAD. Thresholds are RMS on the 0..1 scale.
class VoiceActivityDetector {
  /// RMS (0..1) a frame must reach to open an utterance. The meter in the
  /// microphone settings draws its "trigger" line here.
  static const double kDefaultStartThreshold = 0.009;

  /// RMS a frame must stay under (for [silenceHangover]) to close an utterance.
  static const double kDefaultEndThreshold = 0.005;

  /// Silence after speech before an utterance is considered finished. Lower =
  /// snappier commands, higher = more tolerant of mid-sentence pauses.
  static const Duration kDefaultSilenceHangover = Duration(milliseconds: 380);

  VoiceActivityDetector({
    this.sampleRate = 16000,
    this.frame = const Duration(milliseconds: 30),
    this.silenceHangover = kDefaultSilenceHangover,
    this.minUtterance = const Duration(milliseconds: 300),
    this.maxUtterance = const Duration(seconds: 15),
    this.preRoll = const Duration(milliseconds: 240),
    this.startThreshold = kDefaultStartThreshold,
    this.endThreshold = kDefaultEndThreshold,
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

  bool get isSpeaking => _speaking;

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
    final u = (_speaking && _voicedFrames >= _minFrames)
        ? _join(_utterance)
        : null;
    _reset();
    return u;
  }

  Uint8List? _processFrame(Uint8List frameBytes) {
    final rms = pcm16Rms(frameBytes);

    if (!_speaking) {
      _preRollBuf.add(frameBytes);
      if (_preRollBuf.length > _preRollFrames) _preRollBuf.removeAt(0);
      if (rms >= startThreshold) {
        _speaking = true;
        _silenceRun = 0;
        _voicedFrames = 1;
        _utterance
          ..clear()
          ..addAll(_preRollBuf);
        _preRollBuf.clear();
      }
      return null;
    }

    _utterance.add(frameBytes);
    if (rms < endThreshold) {
      _silenceRun++;
    } else {
      _silenceRun = 0;
      _voicedFrames++;
    }

    final ended = _silenceRun >= _hangoverFrames;
    final tooLong = _utterance.length >= _maxFrames;
    if (ended || tooLong) {
      final u = _voicedFrames >= _minFrames ? _join(_utterance) : null;
      _reset();
      return u;
    }
    return null;
  }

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
    _utterance.clear();
    _preRollBuf.clear();
  }
}
