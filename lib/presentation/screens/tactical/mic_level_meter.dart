import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/audio/mic_level_probe.dart';

import '../../../core/audio/voice_activity_detector.dart';
import '../../../l10n/app_localizations.dart';
import '../../providers/audio_providers.dart';
import '../../providers/listening_providers.dart';
import '../../theme/ava_theme.dart';

// Perceptual mapping of RMS (0..1) to a 0..1 bar fill. Speech RMS rarely
// exceeds ~0.15; the curve gives quiet speech visible travel.
double _scale(double rms) =>
    math.pow((rms / 0.15).clamp(0.0, 1.0), 0.55).toDouble();

final double _startFrac = _scale(VoiceActivityDetector.kDefaultStartThreshold);
final double _endFrac = _scale(VoiceActivityDetector.kDefaultEndThreshold);

/// Overrides the meter's default hint line when it isn't actively capturing —
/// so a failed device open and a genuinely silent room never look identical.
enum _MeterCaption { waiting, error }

/// Full VU meter for the microphone settings section.
///
/// While continuous listening is running it mirrors the pipeline's own level
/// stream; otherwise it opens the mic through a [MicLevelProbe] so the device
/// can be tested before arming. A marker shows the VAD trigger level — the
/// bars must cross it for speech to be picked up.
class MicLevelMeter extends ConsumerStatefulWidget {
  const MicLevelMeter({super.key});

  @override
  ConsumerState<MicLevelMeter> createState() => _MicLevelMeterState();
}

class _MicLevelMeterState extends ConsumerState<MicLevelMeter> {
  StreamSubscription<double>? _sub;
  MicLevelProbe? _probe;
  double _display = 0;
  String _sig = '';
  _MeterCaption? _caption;

  @override
  void dispose() {
    _sub?.cancel();
    // Provider is autoDispose and will tear the probe down; stop capture now so
    // the device frees the instant the meter leaves the tree.
    _probe?.stop();
    super.dispose();
  }

  Future<void> _resync({
    required bool listeningEnabled,
    required bool running,
    required bool permitted,
    required String? deviceId,
  }) async {
    await _sub?.cancel();
    _sub = null;
    final probe = _probe;
    if (probe == null) return;

    // The probe opens its own `record` handle. Never run it while continuous
    // listening is enabled — the pipeline owns the mic then (even during the
    // seconds before it reaches `running`), and two capture sessions on one
    // macOS device drop each other.
    if (listeningEnabled || !permitted) {
      await probe.stop();
      if (running) {
        _sub = ref.read(voiceListenerProvider).levels.listen(_onLevel);
        _setCaption(null);
      } else {
        _setDisplay(0);
        _setCaption(listeningEnabled ? _MeterCaption.waiting : null);
      }
      return;
    }
    try {
      await probe.start(deviceId: deviceId);
      _sub = probe.levels.listen(_onLevel);
      _setCaption(null);
    } catch (_) {
      // MicLevelProbe already logged the failure — still surface it here so a
      // dead device and a silent room don't look identical.
      _setDisplay(0);
      _setCaption(_MeterCaption.error);
    }
  }

  void _onLevel(double v) {
    if (!mounted) return;
    setState(() => _display = math.max(v, _display * 0.86));
  }

  void _setDisplay(double v) {
    if (mounted) setState(() => _display = v);
  }

  void _setCaption(_MeterCaption? c) {
    if (mounted) setState(() => _caption = c);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    _probe = ref.watch(micLevelProbeProvider); // keep the autoDispose alive
    final listeningEnabled = ref.watch(continuousListeningProvider);
    final running = ref.watch(voicePipelineProvider.select((s) => s.running));
    final permitted = ref.watch(micPermissionProvider).value ?? false;
    final deviceId = ref.watch(selectedMicProvider).value?.id;

    final sig = '$listeningEnabled|$running|$permitted|$deviceId';
    if (sig != _sig) {
      _sig = sig;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          _resync(
            listeningEnabled: listeningEnabled,
            running: running,
            permitted: permitted,
            deviceId: deviceId,
          );
        }
      });
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(height: 26, child: _LevelBars(fill: _scale(_display))),
        const SizedBox(height: 6),
        Text(
          switch (_caption) {
            _MeterCaption.waiting => l10n.settingsMicLevelWaiting,
            _MeterCaption.error => l10n.settingsMicLevelError,
            null => l10n.settingsMicLevelHint,
          },
          style: TextStyle(
            color: _caption == _MeterCaption.error
                ? AvaTheme.danger
                : AvaTheme.textDim,
            fontSize: 11,
          ),
        ),
      ],
    );
  }
}

/// A single painted strip rather than a widget per bar: the level updates at
/// mic-frame rate, and rebuilding dozens of boxes each frame churned the
/// semantics tree (Windows accessibility bridge error spam) for no gain.
class _LevelBars extends StatelessWidget {
  const _LevelBars({required this.fill});

  final double fill; // 0..1, already perceptually scaled

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size.infinite,
          painter: _LevelBarsPainter(fill: fill),
        ),
      ),
    );
  }
}

class _LevelBarsPainter extends CustomPainter {
  _LevelBarsPainter({required this.fill});

  final double fill;

  static const _bars = 28;
  static const _gap = 2.0;

  Color _barColor(double frac, bool on) {
    if (!on) return AvaTheme.surfaceHi;
    if (frac >= _startFrac) return AvaTheme.accent;
    if (frac >= _endFrac) return AvaTheme.warn;
    return AvaTheme.ok;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final barW = (size.width - _gap * (_bars - 1)) / _bars;
    if (barW <= 0) return;
    final paint = Paint();
    for (var i = 0; i < _bars; i++) {
      final frac = (i + 1) / _bars;
      paint.color = _barColor(frac, frac <= fill);
      final x = i * (barW + _gap);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(x, 0, barW, size.height),
          const Radius.circular(3),
        ),
        paint,
      );
    }
    final x = (_startFrac * size.width).clamp(0.0, size.width - 1.5);
    canvas.drawRect(
      Rect.fromLTWH(x, 0, 1.5, size.height),
      Paint()..color = AvaTheme.textDim,
    );
  }

  @override
  bool shouldRepaint(_LevelBarsPainter old) => old.fill != fill;
}
