import 'dart:math' as math;
import 'dart:typed_data';

/// The English yes/no-question rise, added to synthesised speech.
///
/// Kokoro gets the "?" but ends every sentence falling, a question included
/// (measured 2026-12-18 with `bf_emma`: "Want me to pop flares?" ends 31%
/// under the sentence's pitch, the same sentence with a full stop 23%), so a
/// question sounds like a statement. This raises the pitch over the end of
/// the clip until it finishes [kRiseAbove] over the sentence's own median,
/// by TD-PSOLA: pitch-period grains re-spaced closer together, so the pitch
/// moves while the length and the voice's timbre stay. Unvoiced sound (an
/// "s", a breath) passes through as it was.

/// How far over the sentence's median pitch the question ends.
const double kRiseAbove = 1.12;

/// How much of the end the rise is spread over.
const Duration kRiseLength = Duration(milliseconds: 420);

/// The least rise applied, in semitones: less is not heard as a question.
const double kMinRiseSemitones = 4;

/// The steepest rise applied, in semitones: past this a voice stops sounding
/// like itself.
const double kMaxRiseSemitones = 8;

/// [samples] (mono, [sampleRate] Hz) with the yes/no-question rise at the
/// end. Returns [samples] itself when there is nothing to raise: a clip too
/// short or with no steady voice in it.
Float32List riseAtEnd(Float32List samples, int sampleRate) {
  final contour = _PitchTrack(samples, sampleRate);
  final median = contour.medianHz;
  if (median == null) return samples;

  final end = contour.lastPitchedSample;
  final length = (kRiseLength.inMicroseconds * sampleRate / 1e6).round();
  final start = end - length;
  if (start <= 0) return samples;

  // Enough to finish over the sentence's pitch, at least [kMinRiseSemitones]
  // so a question that already ends level still lifts, at most
  // [kMaxRiseSemitones]. An end reading far from the median is an octave
  // error, not the voice: then the middle of the range.
  final tailHz = contour.endHz;
  final plausible =
      tailHz != null && tailHz > median * 0.5 && tailHz < median * 1.6;
  final semitones = plausible
      ? (12 * math.log(median * kRiseAbove / tailHz) / math.ln2)
          .clamp(kMinRiseSemitones, kMaxRiseSemitones)
      : (kMinRiseSemitones + kMaxRiseSemitones) / 2;

  // How far up at a point in the tail: nothing at its start, all of it at
  // the end, rising faster towards the end as a spoken question does.
  double ratioAt(int at) {
    final u = ((at - start) / (end - start)).clamp(0.0, 1.0);
    return math.pow(2, semitones * math.pow(u, 1.6) / 12).toDouble();
  }

  // Analysis marks: one per pitch period (10 ms where unvoiced), from a
  // little before the tail so the first grains have something to overlap.
  final lead = (0.02 * sampleRate).round();
  final unvoicedStep = (0.01 * sampleRate).round();
  final marks = <(int at, int period, bool voiced)>[];
  for (var at = math.max(0, start - lead); at < end;) {
    final period = contour.periodNear(at);
    marks.add((at, period ?? unvoicedStep, period != null));
    at += period ?? unvoicedStep;
  }
  if (marks.length < 3) return samples;

  // Synthesis: a two-period Hann grain from the nearest analysis mark,
  // placed every period / ratio; the window sum is divided back out.
  final from = marks.first.$1;
  final out = Float64List(end - from);
  final weight = Float64List(end - from);
  var m = 0;
  for (var at = from; at < end;) {
    while (m + 1 < marks.length &&
        (marks[m + 1].$1 - at).abs() <= (marks[m].$1 - at).abs()) {
      m++;
    }
    final (source, period, voiced) = marks[m];
    for (var i = -period; i < period; i++) {
      final o = at + i - from;
      final s = source + i;
      if (o < 0 || o >= out.length || s < 0 || s >= samples.length) continue;
      final w = 0.5 + 0.5 * math.cos(math.pi * i / period);
      out[o] += samples[s] * w;
      weight[o] += w;
    }
    final step = voiced ? period / ratioAt(at) : period.toDouble();
    at += math.max(1, step.round());
  }

  // Splice it in, cross-faded over the lead so the join can't click.
  final result = Float32List.fromList(samples);
  for (var i = 0; i < out.length; i++) {
    final at = from + i;
    final shifted = weight[i] > 1e-3 ? out[i] / weight[i] : samples[at];
    final fade = (i / lead).clamp(0.0, 1.0);
    result[at] = (samples[at] * (1 - fade) + shifted * fade).toDouble();
  }
  return result;
}

/// Pitch by autocorrelation, 70-400 Hz, over 30 ms windows every 10 ms,
/// worked out only where asked (the median samples every third window) and
/// on a 2x-decimated copy: this runs on the UI isolate after each synthesis,
/// and must cost a few milliseconds, not a frame.
class _PitchTrack {
  _PitchTrack(this.samples, this.sampleRate)
      : hop = (0.01 * sampleRate).round(),
        _low = _decimate(samples),
        _frames = samples.length < (0.03 * sampleRate).round()
            ? 0
            : (samples.length - (0.03 * sampleRate).round()) ~/
                    (0.01 * sampleRate).round() +
                1;

  final Float32List samples;
  final int sampleRate;
  final int hop;
  final Float32List _low;
  final int _frames;
  final Map<int, int?> _periods = {};

  static const _minRms = 0.01;

  int get _lowRate => sampleRate ~/ 2;
  int get _lowWindow => (0.03 * _lowRate).round();

  static Float32List _decimate(Float32List x) {
    final out = Float32List(x.length ~/ 2);
    for (var i = 0; i < out.length; i++) {
      out[i] = (x[2 * i] + x[2 * i + 1]) * 0.5;
    }
    return out;
  }

  /// The pitch period of [frame] in full-rate samples, null when unvoiced.
  int? _period(int frame) => _periods.putIfAbsent(frame, () {
        final at = frame * hop ~/ 2;
        if (at + _lowWindow > _low.length) return null;
        final minLag = _lowRate ~/ 400;
        final maxLag = _lowRate ~/ 70;
        var energy = 0.0;
        for (var i = 0; i < _lowWindow; i++) {
          energy += _low[at + i] * _low[at + i];
        }
        if (math.sqrt(energy / _lowWindow) < _minRms) return null;
        var best = 0.0;
        var lag = 0;
        for (var l = minLag; l <= maxLag; l++) {
          var c = 0.0;
          for (var i = 0; i + l < _lowWindow; i++) {
            c += _low[at + i] * _low[at + i + l];
          }
          if (c > best) {
            best = c;
            lag = l;
          }
        }
        // A weak peak is noise or a fricative: unvoiced.
        return lag > 0 && best / energy > 0.45 ? lag * 2 : null;
      });

  int? periodNear(int at) =>
      _frames == 0 ? null : _period((at / hop).floor().clamp(0, _frames - 1));

  /// The end of the last frame with a pitch: the rise lands on the last
  /// vowel, and what follows it (a final "s", a breath, silence) is left as
  /// it was.
  int get lastPitchedSample {
    final f = _lastSteadyFrame;
    return f == null
        ? 0
        : math.min(samples.length, f * hop + (0.03 * sampleRate).round());
  }

  /// The pitch at the end of the last steady voice, null when there is none.
  double? get endHz {
    final f = _lastSteadyFrame;
    return f == null ? null : sampleRate / _period(f)!;
  }

  /// The last frame that, with the two before it, has a pitch within 15%:
  /// a hiss ("s", "f") can look periodic for one frame, never for three that
  /// agree.
  late final int? _lastSteadyFrame = () {
    for (var f = _frames - 1; f >= 2; f--) {
      final a = _period(f), b = _period(f - 1), c = _period(f - 2);
      if (a == null || b == null || c == null) continue;
      bool near(int x, int y) => (x - y).abs() <= 0.15 * math.max(x, y);
      if (near(a, b) && near(b, c)) return f;
    }
    return null;
  }();

  double? get medianHz {
    final hz = [
      for (var f = 0; f < _frames; f += 3)
        if (_period(f) case final p?) sampleRate / p,
    ]..sort();
    if (hz.length < 5) return null;
    return hz[hz.length ~/ 2];
  }
}
