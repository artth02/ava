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

/// The A.V.A voice visualizer: a row of vertical bars, flat dots at rest. When
/// the mic hears speech a wave is born in the middle and travels out to both
/// sides (see [barHalfHeights]). Colour eases between visual states; the bars
/// themselves move only with the live mic level, and only while there is a
/// voice or a wave still travelling — at rest nothing runs.
///
/// [AvaVoiceBars.compact] is the small strip that sits under the wordmark;
/// [AvaVoiceBars.fill] stretches to whatever space its parent gives it, adding
/// bars as it widens.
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
    Widget paint(Size size, int barCount) => TweenAnimationBuilder<Color?>(
          tween: ColorTween(end: target),
          duration: const Duration(milliseconds: 350),
          builder: (context, color, _) => CustomPaint(
            size: size,
            painter: _BarsPainter(
              color: color ?? target,
              trail: _trail,
              barCount: barCount,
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
                  // ~10px per bar, always an odd count so a bar sits dead centre.
                  final n = ((w / 10).floor().clamp(31, 95)) | 1;
                  return SizedBox(
                      width: w, height: h, child: paint(Size(w, h), n));
                },
              )
            : SizedBox(
                width: widget.size * 2,
                height: widget.size * 0.4,
                child: paint(Size(widget.size * 2, widget.size * 0.4), 32),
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
  });

  final Color color;
  final List<double> trail; // 0..1 each, newest first (see [barHalfHeights])
  final int barCount;

  @override
  void paint(Canvas canvas, Size size) {
    final n = barCount;
    // Gap as a fraction of barWidth so thinner bars also sit closer together;
    // the row spans the whole canvas.
    final barWidth = math.max(1.0, size.width / (n + (n - 1) * 0.45));
    final gap = barWidth * 0.45;
    final mid = size.height / 2;

    final halves = barHalfHeights(
      n: n,
      trail: trail,
      maxHalf: size.height / 2,
      // Idle bars stay small dots however tall the canvas is.
      minHalf: math.max(1.0, math.min(size.height * 0.1, barWidth)),
    );

    final paint = Paint()
      ..color = color
      ..strokeWidth = barWidth
      ..strokeCap = StrokeCap.round;

    final total = n * barWidth + (n - 1) * gap;
    final xOffset = (size.width - total) / 2;
    for (var i = 0; i < n; i++) {
      final x = xOffset + i * (barWidth + gap) + barWidth / 2;
      canvas.drawLine(
          Offset(x, mid - halves[i]), Offset(x, mid + halves[i]), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _BarsPainter old) =>
      old.color != color || old.trail != trail || old.barCount != barCount;
}
