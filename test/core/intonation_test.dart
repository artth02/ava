import 'dart:math' as math;
import 'dart:typed_data';

import 'package:ava/core/audio/intonation.dart';
import 'package:flutter_test/flutter_test.dart';

const _rate = 24000;

/// A voice-like tone (a few harmonics) gliding from [fromHz] to [toHz].
Float32List _glide(double fromHz, double toHz, {double seconds = 1.2}) {
  final n = (seconds * _rate).round();
  final out = Float32List(n);
  var phase = 0.0;
  for (var i = 0; i < n; i++) {
    final hz = fromHz + (toHz - fromHz) * i / n;
    phase += 2 * math.pi * hz / _rate;
    out[i] = 0.3 * (math.sin(phase) + 0.5 * math.sin(2 * phase) + 0.25 * math.sin(3 * phase));
  }
  return out;
}

/// The pitch (Hz) of [x] over [from]..[to] seconds, by autocorrelation.
double _pitchAt(Float32List x, double from, double to) {
  final a = (from * _rate).round(), b = (to * _rate).round();
  var best = 0.0;
  var lag = 0;
  for (var l = _rate ~/ 400; l <= _rate ~/ 70; l++) {
    var c = 0.0;
    for (var i = a; i + l < b; i++) {
      c += x[i] * x[i + l];
    }
    if (c > best) {
      best = c;
      lag = l;
    }
  }
  return _rate / lag;
}

void main() {
  group('riseAtEnd', () {
    test('a falling end now rises over the sentence\'s pitch, same length', () {
      final falling = _glide(210, 150);
      final risen = riseAtEnd(falling, _rate);

      expect(risen.length, falling.length);
      expect(_pitchAt(falling, 1.12, 1.18), lessThan(160));
      expect(_pitchAt(risen, 1.12, 1.18), greaterThan(190));
      // The start of the sentence is left as it was.
      expect(_pitchAt(risen, 0.1, 0.3), closeTo(_pitchAt(falling, 0.1, 0.3), 3));
    });

    test('the rise is at least the minimum, even when the end is already level',
        () {
      final level = _glide(200, 200);
      final risen = riseAtEnd(level, _rate);
      final semitones = 12 *
          math.log(_pitchAt(risen, 1.13, 1.18) / _pitchAt(level, 1.13, 1.18)) /
          math.ln2;
      expect(semitones, greaterThan(kMinRiseSemitones - 1.5));
      expect(semitones, lessThan(kMaxRiseSemitones + 0.5));
    });

    test('silence after the voice is left alone', () {
      final voice = _glide(210, 150);
      final padded = Float32List(voice.length + _rate ~/ 2)..setAll(0, voice);
      final risen = riseAtEnd(padded, _rate);
      expect(risen.sublist(voice.length + 100).every((s) => s == 0), isTrue);
      expect(_pitchAt(risen, 1.12, 1.18), greaterThan(190));
    });

    test('nothing to raise: silence, or a clip too short, comes back as it was',
        () {
      final silence = Float32List(_rate);
      expect(identical(riseAtEnd(silence, _rate), silence), isTrue);
      final blip = _glide(200, 150, seconds: 0.2);
      expect(identical(riseAtEnd(blip, _rate), blip), isTrue);
    });
  });
}
