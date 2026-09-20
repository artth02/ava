import 'dart:math' as math;
import 'dart:typed_data';

/// Frequency ratio of a shift of [semitones]: `2^(n/12)` — above 1 is higher.
double pitchRatio(double semitones) => math.pow(2, semitones / 12).toDouble();

/// Shifts the pitch of mono [samples] by [semitones] by resampling, which moves
/// the voice's formants with it: down sounds like a bigger, more authoritative
/// speaker, up like a smaller one. Fine for a few semitones either way; further
/// than that it stops sounding like the same person.
///
/// Resampling also changes the *length* by `1 / pitchRatio` (lower = longer). A
/// caller that must keep the pace generates the audio faster by that same ratio
/// first (see `KokoroTtsSpeaker`).
///
/// Cubic (Catmull-Rom) interpolation; the result is clipped to −1..1, since
/// interpolation can overshoot a peak.
Float32List shiftPitch(Float32List samples, double semitones) {
  if (semitones == 0 || samples.length < 4) return samples;
  final ratio = pitchRatio(semitones);
  final n = (samples.length / ratio).floor();
  final out = Float32List(n);
  final last = samples.length - 1;

  double at(int i) => samples[i < 0 ? 0 : (i > last ? last : i)];

  for (var i = 0; i < n; i++) {
    final pos = i * ratio;
    final k = pos.floor();
    final t = pos - k;
    final p0 = at(k - 1), p1 = at(k), p2 = at(k + 1), p3 = at(k + 2);
    final v = 0.5 *
        ((2 * p1) +
            (-p0 + p2) * t +
            (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t +
            (-p0 + 3 * p1 - 3 * p2 + p3) * t * t * t);
    out[i] = v < -1 ? -1 : (v > 1 ? 1 : v);
  }
  return out;
}
