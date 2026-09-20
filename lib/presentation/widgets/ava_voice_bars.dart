import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/audio/voice_listener.dart';
import '../providers/ava_state_provider.dart';
import '../providers/listening_providers.dart';
import 'ava_state_colors.dart';

/// Half-height of each of [n] bars, given the voice's recent [trail]
/// (`trail[0]` = the level now, `trail[k]` = k steps ago, each 0..1,
/// perceptually scaled). The bar k places from the middle shows `trail[k]`, so
/// the voice is born in the centre and travels out to both ends as a wave.
/// Silence leaves every bar at [minHalf] (a row of dots). Mirror-symmetric by
/// construction, since a bar only depends on its distance from the centre.
List<double> barHalfHeights({
  required int n,
  required List<double> trail,
  required double maxHalf,
  required double minHalf,
}) {
  assert(trail.isNotEmpty, 'the trail needs at least the current level');
  final c = (n - 1) / 2;
  final travel = math.max(0.0, maxHalf - minHalf) * _kHeadroom;

  return List<double>.generate(n, (i) {
    final k = (i - c).abs(); // bars from the middle (.5 either side for even n)
    final level = trail[math.min(k.floor(), trail.length - 1)].clamp(0.0, 1.0);
    return minHalf + travel * level;
  }, growable: false);
}

// Even the loudest voice leaves this much of the canvas free (no wall of bars).
const _kHeadroom = 0.9;

// The big variant draws in the middle half of the width it is given, so the
// voice has fewer bars to cross and actually gets to the ends.
const _kFillSpan = 0.5;

// Distance from one bar to the next (px), and the bar counts it is kept between:
// a narrow window still gets a readable row, a very wide one a strip of bounded
// size (the wave history holds [_kTrailLen] bars each side of the middle).
const _kBarPitch = 9.0;
const _kFillMinBars = 15;
const _kFillMaxBars = 2 * _kTrailLen - 3; // 61 = middle bar + 30 on each side

/// Bar geometry in px for a canvas of [canvasWidth] x [canvasHeight] holding [n]
/// bars: `width` of each bar, `gap` between neighbours, and `restHalf`, half of
/// the extra length a bar has at rest beyond its round caps (0 = a perfect dot).
///
/// The big variant is thin, airy and rests as almost-round dots; the compact
/// strip keeps its denser look.
@visibleForTesting
({double width, double gap, double restHalf}) barMetrics({
  required double canvasWidth,
  required double canvasHeight,
  required int n,
  required bool fill,
}) {
  final gapRatio = fill ? _kFillGapRatio : _kCompactGapRatio;
  final width = math.max(1.0, canvasWidth / (n + (n - 1) * gapRatio));
  // Resting bars stay small dots however tall the canvas is.
  final restHalf = math.max(
    fill ? 0.0 : 1.0,
    math.min(canvasHeight * 0.1, width * (fill ? _kFillRestHalf : 1.0)),
  );
  return (width: width, gap: width * gapRatio, restHalf: restHalf);
}

// Gap as a fraction of the bar width (so thinner bars also sit closer together).
const _kCompactGapRatio = 0.45;
const _kFillGapRatio = 1.2;

// Half of a resting bar's extra length, in bar widths: a hair over round.
const _kFillRestHalf = 0.1;

// The big variant fades out over this fraction of its width on each side.
const _kEdgeFade = 0.42;

/// The A.V.A voice visualizer: a row of vertical bars, flat dots at rest. When
/// the mic hears speech a wave is born in the middle and travels out to both
/// sides (see [barHalfHeights]). Colour eases between visual states; the bars
/// themselves move only with the live mic level, and only while there is a
/// voice or a wave still travelling — at rest nothing runs.
///
/// [AvaVoiceBars.compact] is the small strip that sits under the wordmark;
/// [AvaVoiceBars.fill] is the big one: it takes the height its parent gives it and
/// draws in the middle half of the width, centred — thin bars that rest as
/// almost-round dots that fade out towards both sides, adding bars as the window
/// widens (up to a limit).
///
/// Depends only on [avaVisualStateProvider] and app-wide providers — no
/// `Scaffold`, sidebar, or screen context.
class AvaVoiceBars extends ConsumerStatefulWidget {
  const AvaVoiceBars.compact({super.key, this.size = 28}) : fill = false;

  const AvaVoiceBars.fill({super.key})
      : size = 0,
        fill = true;

  /// Logo size the compact strip is scaled from (same as `AvaStateLogo.size`).
  final double size;
  final bool fill;

  @override
  ConsumerState<AvaVoiceBars> createState() => _AvaVoiceBarsState();
}

// Mic RMS below this is room noise, not a voice: the bars stay still. (Just
// under the VAD's own start threshold, 0.009.)
const _kNoiseFloor = 0.004;

// RMS at which the bars reach full scale. Ordinary speech near a mic sits around
// 0.02–0.08, so normal talking lands mid-scale and only a loud voice tops out.
const _kFullScale = 0.1;

// Perceptual curve on the scaled level: below 1 lifts quiet syllables, but only
// gently (was 0.6, which made every syllable look loud).
const _kCurve = 0.75;

// One wave step: every step the newest level enters the middle bar and the
// older ones move one bar outward.
const _kStep = Duration(milliseconds: 28);

// Steps of history kept: the wave has faded to nothing well before this, and
// bars further out than the trail simply stay at rest.
const _kTrailLen = 32;

// The wave keeps this fraction of its height on every bar it travels, so it dies
// out a short way from the middle instead of reaching the ends (~0.14 left after
// 10 bars, ~0.02 after 20); entries below the floor snap to rest.
const _kTravelDecay = 0.82;
const _kTrailFloor = 0.02;

// The smoothed level follows a louder voice at this fraction per step, and dies
// away by this factor per step once it is quieter — so a syllable swells and
// fades rather than flickering.
const _kAttack = 0.5;
const _kDecay = 0.86;

class _AvaVoiceBarsState extends ConsumerState<AvaVoiceBars> {
  StreamSubscription<double>? _levelSub;
  Timer? _tick; // runs only while a voice or a wave is on screen
  double _peak = 0; // loudest raw RMS since the last step
  double _env = 0; // smoothed raw RMS
  List<double> _trail = List<double>.filled(_kTrailLen, 0); // [0] = the middle

  @override
  void initState() {
    super.initState();
    _subscribe(ref.read(voiceListenerProvider));
  }

  @override
  void dispose() {
    _levelSub?.cancel();
    _tick?.cancel();
    super.dispose();
  }

  // Follow the mic directly — not the "hearing" visual state, which only turns
  // on after the VAD has debounced the first frames of speech — so the bars
  // move from the very first syllable.
  void _subscribe(VoiceListener listener) {
    _levelSub?.cancel();
    _levelSub = listener.levels.listen(_onLevel);
  }

  void _onLevel(double v) {
    if (!mounted) return;
    _peak = math.max(_peak, v);
    // Room noise while at rest must do nothing at all: the mic reports ~30–50
    // times a second, and waking the timer for each of those would repaint (and
    // present a frame) ~20 times a second forever.
    if (v > _kNoiseFloor) _tick ??= Timer.periodic(_kStep, _step);
  }

  // Room noise -> 0, ordinary speech -> mid-scale, a shout -> the top.
  static double _shape(double raw) {
    final scaled =
        ((raw - _kNoiseFloor) / (_kFullScale - _kNoiseFloor)).clamp(0.0, 1.0);
    return math.pow(scaled, _kCurve).toDouble();
  }

  void _step(Timer timer) {
    if (!mounted) return timer.cancel();
    _env = _peak > _env ? _env + (_peak - _env) * _kAttack : _env * _kDecay;
    if (_env < _kNoiseFloor) _env = 0;
    _peak = 0;
    final next = <double>[
      _shape(_env),
      for (final v in _trail.take(_kTrailLen - 1)) v * _kTravelDecay,
    ].map((v) => v < _kTrailFloor ? 0.0 : v).toList(growable: false);
    // Voice gone and the last wave has faded out: stop running.
    if (_env == 0 && next.every((v) => v == 0)) {
      timer.cancel();
      _tick = null;
    }
    // Only touch the widget when what is drawn changes: a rebuild presents a
    // frame, and an idle window should present none. (A new list also makes the
    // painter repaint, since it compares the trail by identity.)
    if (!_sameTrail(next, _trail)) setState(() => _trail = next);
  }

  static bool _sameTrail(List<double> a, List<double> b) {
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(avaVisualStateProvider);
    final outcome = state == AvaVisualState.executed
        ? avaOutcomeColorFor(ref.watch(lastCommandOutcomeProvider))
        : null;
    // The listener is rebuilt when e.g. the end-of-speech delay changes; follow
    // the new one.
    ref.listen<VoiceListener>(
        voiceListenerProvider, (_, next) => _subscribe(next));
    final target = avaStateColor(state, outcome);

    // The colour eases between states with an implicit animation; the wave
    // itself is stepped by [_step]. At rest nothing animates.
    Widget paint(Size size, int barCount, {required bool fill}) =>
        TweenAnimationBuilder<Color?>(
          tween: ColorTween(end: target),
          duration: const Duration(milliseconds: 350),
          builder: (context, color, _) => CustomPaint(
            size: size,
            painter: _BarsPainter(
              color: color ?? target,
              trail: _trail,
              barCount: barCount,
              fill: fill,
            ),
          ),
        );

    // Decorative: excluded from semantics, and its own repaint layer, so the
    // animation touches neither the accessibility bridge nor the surrounding
    // layout.
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: widget.fill
            ? LayoutBuilder(
                builder: (context, constraints) {
                  final w = constraints.maxWidth;
                  final h = constraints.hasBoundedHeight
                      ? math.min(constraints.maxHeight, _fillMaxHeight)
                      : _fillMaxHeight;
                  // The middle half of the width, centred; one bar per pitch,
                  // always an odd count so a bar sits dead centre.
                  final avail = w * _kFillSpan;
                  final n = ((avail / _kBarPitch)
                          .floor()
                          .clamp(_kFillMinBars, _kFillMaxBars)) |
                      1;
                  final drawW = math.min(avail, n * _kBarPitch);
                  return Center(
                    child: SizedBox(
                      width: drawW,
                      height: h,
                      child: paint(Size(drawW, h), n, fill: true),
                    ),
                  );
                },
              )
            : SizedBox(
                width: widget.size * 2,
                height: widget.size * 0.4,
                child: paint(Size(widget.size * 2, widget.size * 0.4), 32,
                    fill: false),
              ),
      ),
    );
  }

  /// Tallest the fill variant grows. The resting dots sit at the middle of this
  /// area, so a modest cap keeps them close under the card, and a very tall
  /// window doesn't stretch the bars into a wall.
  static const _fillMaxHeight = 260.0;
}

class _BarsPainter extends CustomPainter {
  _BarsPainter({
    required this.color,
    required this.trail,
    required this.barCount,
    required this.fill,
  });

  final Color color;
  final List<double> trail; // 0..1 each, newest first (see [barHalfHeights])
  final int barCount;
  final bool fill; // the big variant's look (see [barMetrics])

  @override
  void paint(Canvas canvas, Size size) {
    final n = barCount;
    // The row spans the whole canvas.
    final m = barMetrics(
        canvasWidth: size.width, canvasHeight: size.height, n: n, fill: fill);
    final mid = size.height / 2;

    final halves = barHalfHeights(
      n: n,
      trail: trail,
      maxHalf: size.height / 2,
      minHalf: m.restHalf,
    );

    final total = n * m.width + (n - 1) * m.gap;
    final xOffset = (size.width - total) / 2;

    final paint = Paint()
      ..color = color
      ..strokeWidth = m.width
      ..strokeCap = StrokeCap.round;
    if (fill) {
      // One horizontal gradient across the row: solid in the middle, fading to
      // nothing over the outer [_kEdgeFade] on each side. Bars are vertical, so
      // each takes the colour at its own x.
      paint.shader = LinearGradient(
        colors: [
          color.withValues(alpha: 0),
          color,
          color,
          color.withValues(alpha: 0),
        ],
        stops: const [0, _kEdgeFade, 1 - _kEdgeFade, 1],
      ).createShader(Rect.fromLTWH(xOffset, 0, total, size.height));
    }

    for (var i = 0; i < n; i++) {
      final x = xOffset + i * (m.width + m.gap) + m.width / 2;
      canvas.drawLine(
          Offset(x, mid - halves[i]), Offset(x, mid + halves[i]), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _BarsPainter old) =>
      old.color != color ||
      old.trail != trail ||
      old.barCount != barCount ||
      old.fill != fill;
}
