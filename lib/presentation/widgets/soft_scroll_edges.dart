import 'dart:ui' show ImageFilter;

import 'package:flutter/material.dart';

import '../theme/ava_theme.dart';

/// Height of the soft strip at each end of the list.
const double kSoftEdgeHeight = 28;

/// Blur and tint where the list meets the panel's edge.
const double _kEdgeSigma = 7;
const double _kEdgeTint = 0.5;

/// The strip is at full strength once this much is scrolled past its end.
const double _kFullStrengthAfter = 24;

const int _kBands = 7;

/// A scrolling [child] that softens into the panel at its top and bottom: a
/// blur that grows toward the edge under a light tint of the panel's colour.
/// Each end shows only while there is more to scroll that way.
class SoftScrollEdges extends StatefulWidget {
  const SoftScrollEdges({super.key, required this.child});

  final Widget child;

  @override
  State<SoftScrollEdges> createState() => _SoftScrollEdgesState();
}

class _SoftScrollEdgesState extends State<SoftScrollEdges> {
  double _top = 0;
  double _bottom = 0;

  bool _update(ScrollMetrics metrics, int depth) {
    // A list inside the list (or a text field) is not what the edges follow.
    if (depth != 0 || metrics.axis != Axis.vertical) return false;
    final top = (metrics.extentBefore / _kFullStrengthAfter).clamp(0.0, 1.0);
    final bottom = (metrics.extentAfter / _kFullStrengthAfter).clamp(0.0, 1.0);
    if (top != _top || bottom != _bottom) {
      setState(() {
        _top = top;
        _bottom = bottom;
      });
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollMetricsNotification>(
      onNotification: (n) => _update(n.metrics, n.depth),
      child: NotificationListener<ScrollUpdateNotification>(
        onNotification: (n) => _update(n.metrics, n.depth),
        child: Stack(
          fit: StackFit.expand,
          children: [
            widget.child,
            if (_top > 0)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                height: kSoftEdgeHeight,
                child: SoftEdge(strength: _top, atTop: true),
              ),
            if (_bottom > 0)
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                height: kSoftEdgeHeight,
                child: SoftEdge(strength: _bottom, atTop: false),
              ),
          ],
        ),
      ),
    );
  }
}

/// One soft strip. [strength] (0-1) scales the blur and the tint themselves:
/// a backdrop blur under an `Opacity` would have nothing behind it to blur.
class SoftEdge extends StatelessWidget {
  const SoftEdge({super.key, required this.strength, required this.atTop})
      : assert(strength > 0 && strength <= 1, 'strength must be in (0, 1]');

  final double strength;
  final bool atTop;

  @override
  Widget build(BuildContext context) {
    const step = kSoftEdgeHeight / _kBands;
    final tint = _kEdgeTint * strength;
    return IgnorePointer(
      child: Stack(
        children: [
          // Band 0 is the innermost; the blur eases in from almost nothing.
          for (var i = 0; i < _kBands; i++)
            Positioned(
              left: 0,
              right: 0,
              top: atTop ? (_kBands - 1 - i) * step : i * step,
              height: step,
              child: ClipRect(
                child: BackdropFilter(
                  filter: _blur(i),
                  child: const SizedBox.expand(),
                ),
              ),
            ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: atTop ? Alignment.bottomCenter : Alignment.topCenter,
                  end: atTop ? Alignment.topCenter : Alignment.bottomCenter,
                  colors: [
                    AvaTheme.surface.withValues(alpha: 0),
                    AvaTheme.surface.withValues(alpha: tint * 0.3),
                    AvaTheme.surface.withValues(alpha: tint),
                  ],
                  stops: const [0, 0.5, 1],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  ImageFilter _blur(int band) {
    final ramp = (band + 1) / _kBands;
    final sigma = _kEdgeSigma * ramp * ramp * strength;
    return ImageFilter.blur(sigmaX: sigma, sigmaY: sigma);
  }
}
