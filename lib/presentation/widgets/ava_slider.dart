import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/ava_theme.dart';

/// A slider drawn by hand instead of Material's [Slider].
///
/// The stock [Slider] (Flutter 3.47) breaks Windows' accessibility bridge:
/// "Failed to update ui::AXTree … will not be in the tree and is not the new
/// root" twice when it appears, then once per frame while it is dragged, and
/// the bridge stays out of sync afterwards (reproduced with a bare `Slider`
/// in a dialog, with or without a value indicator, inside or outside a
/// scrollable — even with its semantics excluded). This one exposes a single
/// plain slider [Semantics] node and has no overlay.
class AvaSlider extends StatefulWidget {
  const AvaSlider({
    super.key,
    required this.value,
    required this.onChanged,
    this.min = 0,
    this.max = 1,
    this.divisions,
    this.label,
  }) : assert(max > min, 'max must be greater than min');

  final double value;
  final ValueChanged<double>? onChanged;
  final double min;
  final double max;
  final int? divisions;

  /// Spoken value and hover tooltip text; defaults to a percentage.
  final String? label;

  @override
  State<AvaSlider> createState() => _AvaSliderState();
}

class _AvaSliderState extends State<AvaSlider> {
  static const _thumb = 8.0; // thumb radius
  static const _track = 4.0;
  static const _height = 40.0;

  final _focus = FocusNode(debugLabel: 'AvaSlider');
  bool _hover = false;
  bool _focused = false;

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  double get _frac =>
      ((widget.value - widget.min) / (widget.max - widget.min)).clamp(0.0, 1.0);

  /// Arrow-key / a11y step: one division, or a tenth of the range.
  double get _step =>
      (widget.max - widget.min) *
      (widget.divisions != null ? 1 / widget.divisions! : 0.1);

  double _snap(double v) {
    final d = widget.divisions;
    if (d == null) return v;
    final f = (v - widget.min) / (widget.max - widget.min);
    return widget.min + (f * d).round() / d * (widget.max - widget.min);
  }

  void _set(double v) {
    final change = widget.onChanged;
    if (change == null) return;
    final next = _snap(v.clamp(widget.min, widget.max));
    if (next != widget.value) change(next);
  }

  void _fromDx(double dx, double width) {
    _focus.requestFocus(); // so the arrow keys work right after a click
    final usable = math.max(1.0, width - _thumb * 2);
    final f = ((dx - _thumb) / usable).clamp(0.0, 1.0);
    _set(widget.min + f * (widget.max - widget.min));
  }

  String _spoken(double v) => v == widget.value && widget.label != null
      ? widget.label!
      : '${(((v - widget.min) / (widget.max - widget.min)) * 100).round()}%';

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onChanged != null;
    final up = (widget.value + _step).clamp(widget.min, widget.max);
    final down = (widget.value - _step).clamp(widget.min, widget.max);

    return Semantics(
      slider: true,
      enabled: enabled,
      value: _spoken(widget.value),
      increasedValue: _spoken(up),
      decreasedValue: _spoken(down),
      onIncrease: enabled ? () => _set(up) : null,
      onDecrease: enabled ? () => _set(down) : null,
      excludeSemantics: true,
      child: FocusableActionDetector(
        focusNode: _focus,
        enabled: enabled,
        mouseCursor: enabled ? AvaTheme.clickable : MouseCursor.defer,
        onShowHoverHighlight: (v) => setState(() => _hover = v),
        onShowFocusHighlight: (v) => setState(() => _focused = v),
        shortcuts: const {
          SingleActivator(LogicalKeyboardKey.arrowRight): _StepIntent(1),
          SingleActivator(LogicalKeyboardKey.arrowUp): _StepIntent(1),
          SingleActivator(LogicalKeyboardKey.arrowLeft): _StepIntent(-1),
          SingleActivator(LogicalKeyboardKey.arrowDown): _StepIntent(-1),
        },
        actions: {
          _StepIntent: CallbackAction<_StepIntent>(
            onInvoke: (i) => _set(widget.value + i.direction * _step),
          ),
        },
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: enabled
                  ? (d) => _fromDx(d.localPosition.dx, width)
                  : null,
              onHorizontalDragStart: enabled
                  ? (d) => _fromDx(d.localPosition.dx, width)
                  : null,
              onHorizontalDragUpdate: enabled
                  ? (d) => _fromDx(d.localPosition.dx, width)
                  : null,
              child: CustomPaint(
                size: Size(width, _height),
                painter: _SliderPainter(
                  frac: _frac,
                  enabled: enabled,
                  halo: _hover || _focused,
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _StepIntent extends Intent {
  const _StepIntent(this.direction);
  final int direction;
}

class _SliderPainter extends CustomPainter {
  _SliderPainter({
    required this.frac,
    required this.enabled,
    required this.halo,
  });

  final double frac;
  final bool enabled;
  final bool halo;

  @override
  void paint(Canvas canvas, Size size) {
    final active = enabled ? AvaTheme.accent : AvaTheme.textDim;
    final cy = size.height / 2;
    final left = _AvaSliderState._thumb;
    final right = size.width - _AvaSliderState._thumb;
    final x = left + (right - left) * frac;

    final track = Paint()
      ..strokeWidth = _AvaSliderState._track
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(left, cy),
      Offset(right, cy),
      track..color = AvaTheme.textDim.withValues(alpha: 0.3),
    );
    canvas.drawLine(Offset(left, cy), Offset(x, cy), track..color = active);

    if (halo) {
      canvas.drawCircle(
        Offset(x, cy),
        18,
        Paint()..color = active.withValues(alpha: 0.16),
      );
    }
    canvas.drawCircle(
      Offset(x, cy),
      _AvaSliderState._thumb,
      Paint()..color = active,
    );
  }

  @override
  bool shouldRepaint(_SliderPainter old) =>
      old.frac != frac || old.enabled != enabled || old.halo != halo;
}
