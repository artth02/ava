import 'dart:typed_data';

import 'pcm.dart';

/// Hears the pilot talking over A.V.A's own spoken reply ("barge-in"), with no
/// echo canceller: an energy gate set above the level A.V.A's voice reaches the
/// mic.
///
/// Why energy and not a real AEC: `record` on Windows ignores `echoCancel` (a
/// plain Media Foundation source reader), only Kokoro hands us the samples it
/// plays (Edge is an MP3 through `audioplayers`, the system voice is SAPI), and
/// the playback-to-capture delay through WASAPI is unknown. A gate is cheap and
/// works for the case that matters most: on a headset A.V.A barely reaches the
/// mic, so normal speech clears the gate at once. On speakers the pilot has to
/// speak clearly louder than A.V.A sounds at the mic ([margin]).
///
/// Lifecycle, one gate per reply:
///  - **before [playbackStarted]** nothing plays yet (Kokoro is synthesising,
///    Edge is fetching) and nothing fires: there is nothing to talk over, and
///    Kokoro renders a long reply whole first (7-15 s for ~30 s of speech),
///    long enough for room chatter to cancel it unheard (measured: 3 of 8
///    long replies, `tool/bench/barge_in_probe.dart`). What is said meanwhile
///    is dropped, as it is with capture closed;
///  - **calibrating** for [calibration] after playback starts: every frame is
///    taken as echo ([echoPeak] is the loudest), nothing fires. This is what
///    makes the gate low on a headset and high on speakers;
///  - **armed**: [onsetFrames] consecutive frames at or over [threshold]
///    (`max(minThreshold, floorGate, echoPeak * margin)`) fire once. A quieter
///    frame still raises [echoPeak], so the gate follows A.V.A getting louder
///    gradually; it never comes down within a reply.
///
/// Feed it the raw PCM16LE mic stream via [add]. Thresholds are RMS on 0..1,
/// like [VoiceActivityDetector]'s.
class BargeInGate {
  /// How far over the echo the pilot must be: 2.5x is 8 dB.
  static const double kDefaultMargin = 2.5;

  /// Below this nothing is speech, whatever the room (VAD's start threshold is
  /// 0.009; a little more, since a false barge-in costs a reply).
  static const double kDefaultMinThreshold = 0.012;

  BargeInGate({
    required this.floorGate,
    this.sampleRate = 16000,
    this.frame = const Duration(milliseconds: 20),
    this.calibration = const Duration(milliseconds: 500),
    this.margin = kDefaultMargin,
    this.minThreshold = kDefaultMinThreshold,
    this.onsetFrames = 6,
    this.leadFrames = 5,
  }) : assert(margin >= 1),
       assert(onsetFrames >= 1),
       _frameBytes = (sampleRate * frame.inMilliseconds ~/ 1000) * 2,
       _calibrationFrames = calibration.inMilliseconds ~/ frame.inMilliseconds;

  /// The room's open gate (the VAD's) when the reply began.
  final double floorGate;
  final int sampleRate;
  final Duration frame;
  final Duration calibration;
  final double margin;
  final double minThreshold;

  /// Frames over the gate in a row that make a barge-in (6 x 20 ms = 120 ms:
  /// longer than a click or a plosive of A.V.A's, short enough to stop it
  /// well inside 300 ms).
  final int onsetFrames;

  /// Frames kept from just before the onset, so the word that fired the gate
  /// is not clipped from the utterance handed on ([onset]).
  final int leadFrames;

  final int _frameBytes;
  final int _calibrationFrames;
  final _pending = BytesBuilder(copy: false);
  final List<Uint8List> _lead = [];
  final List<Uint8List> _run = [];
  bool _started = false;
  int _calibrated = 0;
  double _echoPeak = 0;
  bool _fired = false;
  int _frames = 0;
  int _firedAtFrame = -1;

  bool get fired => _fired;
  bool get isCalibrating => _started && _calibrated < _calibrationFrames;

  /// Loudest echo heard so far (RMS 0..1); 0 before playback starts.
  double get echoPeak => _echoPeak;

  /// Loudest frame once armed, and the gate it was measured against: how much
  /// headroom A.V.A's own voice left (a bench reads it).
  double get loudestArmed => _loudestArmed;
  double _loudestArmed = 0;

  /// The level a frame must reach to count towards a barge-in right now.
  double get threshold {
    var t = minThreshold > floorGate ? minThreshold : floorGate;
    final echo = _echoPeak * margin;
    if (echo > t) t = echo;
    return t;
  }

  /// Frames seen since the gate was made, and the one it fired on (-1 before):
  /// a bench reads the detection delay off them.
  int get frames => _frames;
  int get firedAtFrame => _firedAtFrame;

  /// The speaker's output has started: calibrate on what follows.
  void playbackStarted() {
    if (_started) return;
    _started = true;
    _run.clear();
  }

  /// Consume [pcm]; true exactly once, on the chunk that makes the barge-in.
  /// After that [add] keeps returning false.
  bool add(Uint8List pcm) {
    if (_fired) return false;
    _pending.add(pcm);
    while (_pending.length >= _frameBytes) {
      final all = _pending.takeBytes();
      final f = Uint8List.sublistView(all, 0, _frameBytes);
      if (all.length > _frameBytes) {
        _pending.add(Uint8List.sublistView(all, _frameBytes));
      }
      if (_frame(f)) {
        // What is left of this chunk belongs to the pilot's utterance too.
        final rest = _pending.takeBytes();
        if (rest.isNotEmpty) _run.add(rest);
        return true;
      }
    }
    return false;
  }

  bool _frame(Uint8List f) {
    _frames++;
    if (!_started) return false;
    final rms = pcm16Rms(f);
    if (isCalibrating) {
      _calibrated++;
      if (rms > _echoPeak) _echoPeak = rms;
      _keepLead(f);
      return false;
    }
    if (rms > _loudestArmed) _loudestArmed = rms;
    if (rms >= threshold) {
      _run.add(f);
      if (_run.length >= onsetFrames) {
        _fired = true;
        _firedAtFrame = _frames;
        return true;
      }
      return false;
    }
    // A quieter frame ends a run: what it held was A.V.A, a little louder.
    for (final r in _run) {
      _keepLead(r);
    }
    _run.clear();
    if (rms > _echoPeak) _echoPeak = rms;
    _keepLead(f);
    return false;
  }

  void _keepLead(Uint8List f) {
    _lead.add(f);
    if (_lead.length > leadFrames) _lead.removeAt(0);
  }

  /// The audio from just before the onset through the frame that fired: the
  /// start of what the pilot is saying. Empty until [fired].
  Uint8List get onset {
    if (!_fired) return Uint8List(0);
    final bb = BytesBuilder(copy: false);
    for (final f in _lead) {
      bb.add(f);
    }
    for (final f in _run) {
      bb.add(f);
    }
    return bb.toBytes();
  }
}
