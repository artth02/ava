import 'dart:math' as math;
import 'dart:typed_data';

import 'package:ava/core/audio/pitch_shift.dart';
import 'package:flutter_test/flutter_test.dart';

/// A pure tone: [hz] for [seconds] at [rate] samples per second.
Float32List sine(double hz, {double seconds = 0.5, int rate = 24000}) =>
    Float32List.fromList([
      for (var i = 0; i < (seconds * rate).round(); i++)
        0.5 * math.sin(2 * math.pi * hz * i / rate),
    ]);

/// Frequency of a clean tone, from its zero crossings.
double frequency(Float32List x, {int rate = 24000}) {
  var crossings = 0;
  for (var i = 1; i < x.length; i++) {
    if (x[i - 1] < 0 && x[i] >= 0) crossings++;
  }
  return crossings / (x.length / rate);
}

void main() {
  test('pitchRatio: an octave is a factor of two, and 0 is no change', () {
    expect(pitchRatio(0), 1);
    expect(pitchRatio(12), closeTo(2, 1e-12));
    expect(pitchRatio(-12), closeTo(0.5, 1e-12));
    expect(pitchRatio(-1.5), lessThan(1));
  });

  test('0 semitones returns the audio untouched', () {
    final x = sine(300);
    expect(identical(shiftPitch(x, 0), x), isTrue);
  });

  test('an octave down halves the frequency and doubles the length', () {
    final x = sine(440);
    final y = shiftPitch(x, -12);
    expect(frequency(y), closeTo(220, 4));
    expect(y.length, closeTo(x.length * 2, 2));
  });

  test('an octave up doubles the frequency and halves the length', () {
    final x = sine(220);
    final y = shiftPitch(x, 12);
    expect(frequency(y), closeTo(440, 8));
    expect(y.length, closeTo(x.length / 2, 2));
  });

  test('a small shift lands where the semitone maths says', () {
    final x = sine(400);
    final down = frequency(shiftPitch(x, -3));
    expect(down, closeTo(400 * pitchRatio(-3), 5)); // ~336 Hz, a minor third down
    expect(down, lessThan(400));
    expect(frequency(shiftPitch(x, 2)), greaterThan(400));
  });

  test('length follows 1 / ratio, which is what the speaker compensates for',
      () {
    final x = sine(300, seconds: 1);
    for (final n in [-3.0, -1.5, 1.0, 3.0]) {
      expect(shiftPitch(x, n).length, closeTo(x.length / pitchRatio(n), 2),
          reason: '$n st');
    }
  });

  test('the shifted audio never leaves -1..1, even from a full-scale tone', () {
    final loud = Float32List.fromList([
      for (var i = 0; i < 4000; i++) i.isEven ? 1.0 : -1.0, // worst case for overshoot
    ]);
    for (final n in [-3.0, 2.0, 3.0]) {
      final y = shiftPitch(loud, n);
      expect(y.every((v) => v >= -1 && v <= 1), isTrue, reason: '$n st');
    }
  });

  test('a clip too short to interpolate is returned as it is', () {
    final tiny = Float32List.fromList([0.1, 0.2, 0.3]);
    expect(identical(shiftPitch(tiny, -2), tiny), isTrue);
    expect(shiftPitch(Float32List(0), 2), isEmpty);
  });

  test('silence stays silence', () {
    expect(shiftPitch(Float32List(2000), -2).every((v) => v == 0), isTrue);
  });
}
