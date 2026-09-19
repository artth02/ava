import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart' show Ticker;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/ava_state_provider.dart';
import '../providers/listening_providers.dart';
import '../theme/ava_theme.dart';

/// Bar-visualizer parameters for one state — an audio-equalizer look
/// (fixed bar positions, animated heights) instead of a single traveling
/// line, per the reference image: a persistent bar row under the wordmark,
/// flat/dotted at rest and reactive while actually listening.
class _BarProfile {
  const _BarProfile({
    required this.activity,
    required this.phaseSpeed,
    required this.micReactive,
  });

  final double activity; // 0..1, overall bar-height envelope scale
  final double phaseSpeed; // cycles/sec for the synthetic ripple animation
  final bool micReactive; // true only while actually hearing speech

  static _BarProfile lerp(_BarProfile a, _BarProfile b, double t) =>
      _BarProfile(
        activity: lerpDouble(a.activity, b.activity, t)!,
        phaseSpeed: lerpDouble(a.phaseSpeed, b.phaseSpeed, t)!,
        micReactive: t < 0.5 ? a.micReactive : b.micReactive,
      );
}

// Idle/executed: tiny, flat — the "always-visible dotted line" at rest.
const _idleProfile =
    _BarProfile(activity: 0.10, phaseSpeed: 0, micReactive: false);
const _listeningProfile =
    _BarProfile(activity: 1.0, phaseSpeed: 4, micReactive: true);
const _processingProfile =
    _BarProfile(activity: 0.85, phaseSpeed: 5, micReactive: false);
const _speakingProfile =
    _BarProfile(activity: 0.65, phaseSpeed: 2.5, micReactive: false);

_BarProfile _profileFor(AvaVisualState state) => switch (state) {
      AvaVisualState.idle || AvaVisualState.executed => _idleProfile,
      AvaVisualState.listening => _listeningProfile,
      AvaVisualState.processing => _processingProfile,
      AvaVisualState.speaking => _speakingProfile,
    };

Color _colorFor(AvaVisualState state, AvaOutcomeColor? outcome) =>
    switch (state) {
      AvaVisualState.executed => switch (outcome) {
          AvaOutcomeColor.red => AvaTheme.danger,
          AvaOutcomeColor.yellow => AvaTheme.warn,
          AvaOutcomeColor.green || null => AvaTheme.ok,
        },
      AvaVisualState.listening => AvaTheme.ok,
      AvaVisualState.processing ||
      AvaVisualState.speaking ||
      AvaVisualState.idle =>
        AvaTheme.accent,
    };

const _barCount = 32;

// Per-bar relative height (0..1): a gentle dome (taller mid, shorter ends)
// plus a fixed per-index wobble, so it reads as an audio waveform cluster
// rather than a plain smooth dome or uniform bars — scales to any bar
// count, unlike a hand-typed list.
double _envelopeAt(int i, int n) {
  final center = (n - 1) / 2;
  final dist = center == 0 ? 0.0 : (i - center).abs() / center;
  final dome = 1 - dist * dist * 0.55;
  final wobble = 0.15 * math.sin(i * 2.4);
  return (dome + wobble).clamp(0.22, 1.0);
}

/// The A.V.A state logo: the "AVA" wordmark (set in the AVA face), always visible, with a
/// persistent audio-bar row underneath — flat/dotted at rest, reactive to
/// live mic level while listening, an animated ripple during
/// processing/speaking. Color (both wordmark and bars) eases between
/// states via the same [_morph] controller, snapshotting the current
/// on-screen value as the new starting point on every state change so a
/// transition mid-flight redirects smoothly instead of jumping back.
///
/// Depends only on [avaVisualStateProvider] and app-wide providers — no
/// `Scaffold`, sidebar, or screen context — so this same widget can be
/// dropped into a future overlay window with no changes.
class AvaStateLogo extends ConsumerStatefulWidget {
  const AvaStateLogo({super.key, this.size = 28});

  final double size;

  @override
  ConsumerState<AvaStateLogo> createState() => _AvaStateLogoState();
}

class _AvaStateLogoState extends ConsumerState<AvaStateLogo>
    with TickerProviderStateMixin {
  // Free-running phase clock: accumulates continuously rather than looping
  // 0..1, so `phaseSpeed` can change mid-morph with no wraparound seam to
  // hide. Lives in a ValueNotifier (not setState) so only the painter
  // rebuilds every frame, not the whole widget.
  late final Ticker _phaseTicker;
  final ValueNotifier<double> _phase = ValueNotifier(0);
  Duration _lastTick = Duration.zero;

  late final AnimationController _morph;
  _BarProfile _fromProfile = _idleProfile;
  _BarProfile _toProfile = _idleProfile;
  Color _fromColor = AvaTheme.accent;
  Color _toColor = AvaTheme.accent;
  AvaVisualState? _lastState;

  StreamSubscription<double>? _levelSub;
  double _level = 0;

  @override
  void initState() {
    super.initState();
    _phaseTicker = createTicker(_onPhaseTick)..start();
    _morph = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 350),
    );
  }

  void _onPhaseTick(Duration elapsed) {
    final dt = (elapsed - _lastTick).inMicroseconds / 1e6;
    _lastTick = elapsed;
    final speed =
        _BarProfile.lerp(_fromProfile, _toProfile, _morph.value).phaseSpeed;
    _phase.value += dt * speed;
  }

  @override
  void dispose() {
    _levelSub?.cancel();
    _phaseTicker.dispose();
    _morph.dispose();
    _phase.dispose();
    super.dispose();
  }

  // The probe/pipeline level stream is only meaningful while actually
  // listening — mirrors mic_level_meter.dart's own subscribe/cancel dance.
  void _syncLevelSub(bool wantLevel) {
    if (wantLevel && _levelSub == null) {
      _levelSub = ref.read(voiceListenerProvider).levels.listen((v) {
        // Instant attack, fast decay (0.28) so the bars actually track
        // speech dynamics instead of slowly settling after every peak.
        if (mounted) setState(() => _level = math.max(v, _level * 0.28));
      });
    } else if (!wantLevel && _levelSub != null) {
      _levelSub?.cancel();
      _levelSub = null;
      _level = 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(avaVisualStateProvider);
    final outcome = state == AvaVisualState.executed
        ? avaOutcomeColorFor(ref.watch(lastCommandOutcomeProvider))
        : null;
    _syncLevelSub(state == AvaVisualState.listening);

    if (state != _lastState) {
      // Snapshot whatever's currently on screen (even mid-morph) as the new
      // starting point, so a state change during a transition redirects
      // smoothly instead of jumping back to the old target first.
      _fromProfile = _BarProfile.lerp(_fromProfile, _toProfile, _morph.value);
      _fromColor = Color.lerp(_fromColor, _toColor, _morph.value)!;
      _toProfile = _profileFor(state);
      _toColor = _colorFor(state, outcome);
      _lastState = state;
      _morph.forward(from: 0);
    }

    // Same perceptual curve as mic_level_meter.dart's _scale: raw speech RMS
    // rarely exceeds ~0.15, so a linear mapping barely moves for anything
    // but a shout — this gives quieter, typical speech real visible travel.
    final micLevelFactor = state == AvaVisualState.listening
        ? math.pow((_level / 0.15).clamp(0.0, 1.0), 0.55).toDouble()
        : 0.0;
    // Scaled up with _barCount (22 -> 32) so per-bar width/gap stay the
    // same as before — more bars filling more space, not thinner bars
    // crammed into the old width.
    final width = widget.size * 4.95;
    final barsHeight = widget.size * 0.4;

    return ExcludeSemantics(
      child: AnimatedBuilder(
      animation: Listenable.merge([_morph, _phase]),
      builder: (context, _) {
        final t = _morph.value;
        final color = Color.lerp(_fromColor, _toColor, t)!;
        final profile = _BarProfile.lerp(_fromProfile, _toProfile, t);

        return SizedBox(
          width: width,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // The AVA face draws "A" as a bar-less Λ; it is a single weight,
              // so no fontWeight (a synthesized bold would smear the strokes).
              Text(
                'AVA',
                style: TextStyle(
                  fontFamily: AvaTheme.logoFontFamily,
                  color: color,
                  fontSize: widget.size * 0.95,
                  letterSpacing: widget.size * 0.1,
                  height: 1.0,
                ),
              ),
              SizedBox(height: widget.size * 0.2),
              CustomPaint(
                size: Size(width, barsHeight),
                painter: _BarsPainter(
                  color: color,
                  profile: profile,
                  micLevelFactor: micLevelFactor,
                  phase: _phase.value,
                ),
              ),
            ],
          ),
        );
      },
      ),
    );
  }
}

class _BarsPainter extends CustomPainter {
  _BarsPainter({
    required this.color,
    required this.profile,
    required this.micLevelFactor,
    required this.phase,
  });

  final Color color;
  final _BarProfile profile;
  final double micLevelFactor; // live mic level, only set while listening
  final double phase; // free-running cycle accumulator

  @override
  void paint(Canvas canvas, Size size) {
    const n = _barCount;
    // Gap as a fraction of barWidth (not leftover space) so thinner bars
    // also sit closer together, then center the whole row in the canvas.
    final barWidth = math.max(1.0, size.width / (n * 3.6));
    final gap = barWidth * 0.45;
    final totalWidth = n * barWidth + (n - 1) * gap;
    final xOffset = (size.width - totalWidth) / 2;
    final mid = size.height / 2;
    final maxHalf = size.height / 2;
    final minHalf = math.max(1.0, size.height * 0.1);

    final paint = Paint()
      ..color = color
      ..strokeWidth = barWidth
      ..strokeCap = StrokeCap.round;

    for (var i = 0; i < n; i++) {
      // A bounded wobble, not a full sweep: `shift` oscillates the ripple's
      // position back and forth within a narrow range instead of
      // continuously traveling across the whole row and wrapping around.
      const wobbleSpeed = 0.35;
      const wobbleRange = 0.12;
      final shift =
          wobbleRange * math.sin(phase * wobbleSpeed * 2 * math.pi);
      final travel = math.sin(2 * math.pi * (i / n - shift));
      final dynamicFactor = profile.micReactive
          ? micLevelFactor * (0.5 + 0.5 * travel)
          : 0.5 + 0.5 * travel;
      final activeHalf = maxHalf *
          (_envelopeAt(i, n) * profile.activity * dynamicFactor).clamp(0.0, 1.0);
      final half = math.max(minHalf, activeHalf);
      final x = xOffset + i * (barWidth + gap) + barWidth / 2;
      canvas.drawLine(Offset(x, mid - half), Offset(x, mid + half), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _BarsPainter old) => true;
}
