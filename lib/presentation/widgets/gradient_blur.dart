import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../theme/ava_theme.dart';

/// Blurs what lies behind it more and more toward one end, under a tint of
/// the panel's colour, with no visible line where it starts or grows.
///
/// Three blurs of rising strength each cover the whole area and fade in
/// behind a mask, so they melt into one another. Stacked bands, one blur
/// each, show a seam at every band's edge instead.
class GradientBlur extends StatelessWidget {
  const GradientBlur({
    super.key,
    required this.sigma,
    required this.tint,
    this.towardTop = false,
  })  : assert(sigma > 0, 'sigma must be positive'),
        assert(tint >= 0 && tint <= 1, 'tint must be in [0, 1]');

  /// Blur and tint opacity at the far end.
  final double sigma;
  final double tint;

  /// Grows toward the top instead of the bottom.
  final bool towardTop;

  /// Each blur: its share of [sigma], and where its mask starts and ends, as
  /// fractions of the way to the far end.
  static const _layers = [
    (share: 0.2, from: 0.0, to: 0.5),
    (share: 0.5, from: 0.2, to: 0.75),
    (share: 1.0, from: 0.4, to: 1.0),
  ];

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Stack(
        fit: StackFit.expand,
        children: [
          for (final l in _layers)
            ClipRect(
              child: BackdropFilter(
                filter: ui.ImageFilter.blur(
                    sigmaX: sigma * l.share, sigmaY: sigma * l.share),
                child: CustomPaint(
                  painter: _MaskPainter(
                      from: l.from, to: l.to, towardTop: towardTop),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: towardTop ? Alignment.bottomCenter : Alignment.topCenter,
                end: towardTop ? Alignment.topCenter : Alignment.bottomCenter,
                colors: [
                  for (final t in _steps)
                    AvaTheme.surface.withValues(alpha: tint * _ease(t)),
                ],
                stops: _steps,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A gradient is straight between its stops; enough of them follow [_ease].
const _kStepCount = 12;
final List<double> _steps = [
  for (var i = 0; i <= _kStepCount; i++) i / _kStepCount,
];

/// Smootherstep: flat at both ends, so neither shows as a line.
double _ease(double t) => t * t * t * (t * (t * 6 - 15) + 10);

/// Keeps the blur it is painted on only as far as the eased gradient is
/// opaque: painted inside the backdrop's own layer, `dstIn` masks the blur
/// itself (an `Opacity` or `ShaderMask` around it would leave it nothing to
/// blur).
class _MaskPainter extends CustomPainter {
  const _MaskPainter({
    required this.from,
    required this.to,
    required this.towardTop,
  });

  final double from;
  final double to;
  final bool towardTop;

  @override
  void paint(Canvas canvas, Size size) {
    double y(double along) => size.height * (towardTop ? 1 - along : along);
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..blendMode = BlendMode.dstIn
        ..shader = ui.Gradient.linear(
          Offset(0, y(from)),
          Offset(0, y(to)),
          [for (final t in _steps) Color.fromRGBO(0, 0, 0, _ease(t))],
          _steps,
        ),
    );
  }

  @override
  bool shouldRepaint(_MaskPainter old) =>
      old.from != from || old.to != to || old.towardTop != towardTop;
}
