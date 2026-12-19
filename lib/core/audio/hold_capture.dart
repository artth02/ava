import 'dart:typed_data';

import 'pcm.dart';
import 'voice_activity_detector.dart';

/// What was said while a key was held (push to talk), from a mic that stays
/// open so the first word isn't lost to its start-up.
///
/// Until [press] only the last [preRoll] is kept, and overwritten as it goes:
/// people start talking as they reach for the key.
class HoldCapture {
  HoldCapture({
    this.sampleRate = 16000,
    this.preRoll = const Duration(milliseconds: 240),
    this.maxHold = const Duration(seconds: 30),
    this.minVoice = const Duration(milliseconds: 150),
    this.voiceLevel = VoiceActivityDetector.kDefaultEndThreshold,
  });

  final int sampleRate;
  final Duration preRoll;

  /// Audio past this is not kept: a key held down by accident.
  final Duration maxHold;

  /// With less than this at or over [voiceLevel] (RMS 0..1) nothing was said.
  /// Far more forgiving than the always-on detector: the pilot asked to be
  /// heard.
  final Duration minVoice;
  final double voiceLevel;

  static const _frame = Duration(milliseconds: 30);

  final _before = <Uint8List>[];
  final _held = BytesBuilder(copy: false);
  bool _pressed = false;

  bool get isHeld => _pressed;

  int _bytes(Duration d) => d.inMilliseconds * sampleRate ~/ 1000 * 2;

  /// The key went down. [keepPreRoll] false when the last moment is A.V.A's own
  /// voice.
  void press({bool keepPreRoll = true}) {
    if (_pressed) return;
    _pressed = true;
    if (keepPreRoll) _before.forEach(_held.add);
    _before.clear();
  }

  void add(Uint8List pcm) {
    if (_pressed) {
      if (_held.length < _bytes(maxHold)) _held.add(pcm);
      return;
    }
    _before.add(pcm);
    var kept = _before.fold(0, (n, c) => n + c.length);
    while (_before.isNotEmpty && kept - _before.first.length >= _bytes(preRoll)) {
      kept -= _before.removeAt(0).length;
    }
  }

  /// The key came up: what was said, or null when nothing was.
  Uint8List? release() {
    if (!_pressed) return null;
    _pressed = false;
    final pcm = _held.takeBytes();
    return _hasVoice(pcm) ? pcm : null;
  }

  /// Forgets everything, a hold in progress included.
  void clear() {
    _pressed = false;
    _held.clear();
    _before.clear();
  }

  bool _hasVoice(Uint8List pcm) {
    final size = _bytes(_frame);
    var voiced = 0;
    for (var at = 0; at + size <= pcm.length; at += size) {
      if (pcm16Rms(Uint8List.sublistView(pcm, at, at + size)) >= voiceLevel) voiced++;
    }
    return voiced * _frame.inMilliseconds >= minVoice.inMilliseconds;
  }
}
