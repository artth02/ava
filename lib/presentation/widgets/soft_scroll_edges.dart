import 'package:flutter/material.dart';

import 'gradient_blur.dart';

/// Height of the soft strip at each end of the list.
const double kSoftEdgeHeight = 28;

/// Blur and tint where the list meets the panel's edge.
const double _kEdgeSigma = 7;
const double _kEdgeTint = 0.5;

/// The strip is at full strength once this much is scrolled past its end.
const double _kFullStrengthAfter = 24;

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
    // A reversed list (the chat) starts at the bottom.
    final reversed = metrics.axisDirection == AxisDirection.up;
    final above = reversed ? metrics.extentAfter : metrics.extentBefore;
    final below = reversed ? metrics.extentBefore : metrics.extentAfter;
    final top = (above / _kFullStrengthAfter).clamp(0.0, 1.0);
    final bottom = (below / _kFullStrengthAfter).clamp(0.0, 1.0);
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
  Widget build(BuildContext context) => GradientBlur(
        sigma: _kEdgeSigma * strength,
        tint: _kEdgeTint * strength,
        towardTop: atTop,
      );
}
