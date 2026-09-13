import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/trace/command_trace.dart';
import '../../../l10n/app_localizations.dart';
import '../../theme/ava_theme.dart';

Future<void> showCommandTraceDialog(BuildContext context, CommandTrace trace) {
  return showDialog<void>(
    context: context,
    builder: (_) => CommandTraceDialog(trace: trace),
  );
}

const _canvasBg = Color(0xFF0A0C10);
const _boxBg = Color(0xFF14171D);
const _boxW = 180.0;
const _boxH = 104.0;
const _stepX = _boxW + 46.0;
const _branchY = _boxH + 70.0;

/// One node in the fixed diagram layout: which trace step label it shows,
/// and its position on the canvas.
class _Node {
  const _Node(this.label, this.x, this.y);
  final String label;
  final double x;
  final double y;

  Offset get center => Offset(x + _boxW / 2, y + _boxH / 2);
}

/// Diagrams one command attempt chronologically, laid out and styled to
/// match the reference pipeline diagram: a dark canvas, simple bordered
/// boxes with centered title + detail text, straight arrows, Keybind
/// Resolver/Win32 Injection continuing the main row, and Spoken reply
/// branching off Intent Engine below it. Pannable/zoomable like the
/// reference viewer.
class CommandTraceDialog extends StatefulWidget {
  const CommandTraceDialog({super.key, required this.trace});

  final CommandTrace trace;

  @override
  State<CommandTraceDialog> createState() => _CommandTraceDialogState();
}

class _CommandTraceDialogState extends State<CommandTraceDialog> {
  final _transform = TransformationController();
  double _scale = 1.0;
  bool _fitted = false;

  static const _nodes = [
    _Node('Mic', 0, 0),
    _Node('VAD', _stepX, 0),
    _Node('Speech-to-text', _stepX * 2, 0),
    _Node('Intent Engine', _stepX * 3, 0),
    _Node('Keybind Resolver', _stepX * 4, 0),
    _Node('Win32 Injection', _stepX * 5, 0),
    _Node('Spoken reply', _stepX * 3 + _stepX / 2, _branchY),
  ];

  static const _chain = [
    'Mic',
    'VAD',
    'Speech-to-text',
    'Intent Engine',
    'Keybind Resolver',
    'Win32 Injection',
  ];

  void _zoom(double factor) {
    setState(() {
      _scale = (_scale * factor).clamp(0.4, 2.5);
      _transform.value = Matrix4.diagonal3Values(_scale, _scale, 1);
    });
  }

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final byLabel = {for (final s in widget.trace.steps) s.label: s};
    final byName = {for (final n in _nodes) n.label: n};

    final canvasWidth = _stepX * 6;
    final canvasHeight = _branchY + _boxH;

    return Dialog(
      insetPadding: const EdgeInsets.all(24),
      backgroundColor: _canvasBg,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 12, 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(l10n.traceDialogTitle,
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 16)),
                      const SizedBox(height: 2),
                      Text(
                        '${widget.trace.outcome} · '
                        '${l10n.traceTotalMs(widget.trace.totalMs)}',
                        style: TextStyle(color: AvaTheme.textDim, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.white70),
                  tooltip: l10n.traceClose,
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                if (!_fitted) {
                  // Scale down (never up) so the whole diagram is visible on
                  // first open when the viewport is smaller than the canvas —
                  // pan/zoom from there still reach every box.
                  final fit = math.min(
                    1.0,
                    math.min(
                      constraints.maxWidth / canvasWidth,
                      constraints.maxHeight / canvasHeight,
                    ),
                  ).clamp(0.4, 1.0);
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (!mounted || _fitted) return;
                    setState(() {
                      _fitted = true;
                      _scale = fit;
                      _transform.value = Matrix4.diagonal3Values(fit, fit, 1);
                    });
                  });
                }
                return Stack(
                  children: [
                    Container(color: _canvasBg),
                    ClipRect(
                      child: InteractiveViewer(
                        transformationController: _transform,
                        constrained: false,
                        minScale: 0.4,
                        maxScale: 2.5,
                        // Unbounded so dragging always moves the diagram, even
                        // when it already fits entirely inside a maximized
                        // window — a finite margin gets clamped to a no-op
                        // once child + margin fits inside the viewport.
                        boundaryMargin: const EdgeInsets.all(double.infinity),
                        child: SizedBox(
                          width: canvasWidth,
                          height: canvasHeight,
                          child: Stack(
                            children: [
                              CustomPaint(
                                size: Size(canvasWidth, canvasHeight),
                                painter: _ArrowPainter(
                                  chain: [for (final l in _chain) byName[l]!],
                                  branchFrom: byName['Intent Engine']!,
                                  branchTo: byName['Spoken reply']!,
                                ),
                              ),
                              for (final n in _nodes)
                                Positioned(
                                  left: n.x,
                                  top: n.y,
                                  child:
                                      _StepBox(step: byLabel[n.label], label: n.label),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      right: 12,
                      bottom: 12,
                      child: _ZoomControls(
                        onZoomIn: () => _zoom(1.2),
                        onZoomOut: () => _zoom(1 / 1.2),
                        onReset: () => setState(() => _fitted = false),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _ZoomControls extends StatelessWidget {
  const _ZoomControls({
    required this.onZoomIn,
    required this.onZoomOut,
    required this.onReset,
  });

  final VoidCallback onZoomIn;
  final VoidCallback onZoomOut;
  final VoidCallback onReset;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: _boxBg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: Colors.white24),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            icon: const Icon(Icons.add, size: 18, color: Colors.white70),
            onPressed: onZoomIn,
            visualDensity: VisualDensity.compact,
          ),
          IconButton(
            icon: const Icon(Icons.remove, size: 18, color: Colors.white70),
            onPressed: onZoomOut,
            visualDensity: VisualDensity.compact,
          ),
          IconButton(
            icon: const Icon(Icons.refresh, size: 18, color: Colors.white70),
            onPressed: onReset,
            visualDensity: VisualDensity.compact,
          ),
        ],
      ),
    );
  }
}

class _ArrowPainter extends CustomPainter {
  _ArrowPainter({
    required this.chain,
    required this.branchFrom,
    required this.branchTo,
  });

  final List<_Node> chain;
  final _Node branchFrom;
  final _Node branchTo;

  static const _lineColor = Colors.white38;

  @override
  void paint(Canvas canvas, Size size) {
    for (var i = 0; i < chain.length - 1; i++) {
      final from = Offset(chain[i].x + _boxW, chain[i].y + _boxH / 2);
      final to = Offset(chain[i + 1].x, chain[i + 1].y + _boxH / 2);
      _arrow(canvas, from, to);
    }

    final from = Offset(branchFrom.x + _boxW / 2, branchFrom.y + _boxH);
    final to = Offset(branchTo.x + _boxW / 2, branchTo.y);
    _arrow(canvas, from, to);
  }

  void _arrow(Canvas canvas, Offset from, Offset to) {
    final paint = Paint()
      ..color = _lineColor
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;
    canvas.drawLine(from, to, paint);

    const headLength = 8.0;
    final angle = math.atan2(to.dy - from.dy, to.dx - from.dx);
    final p1 = to -
        Offset(headLength * math.cos(angle - math.pi / 7),
            headLength * math.sin(angle - math.pi / 7));
    final p2 = to -
        Offset(headLength * math.cos(angle + math.pi / 7),
            headLength * math.sin(angle + math.pi / 7));
    final fill = Paint()..color = _lineColor;
    canvas.drawPath(
      Path()
        ..moveTo(to.dx, to.dy)
        ..lineTo(p1.dx, p1.dy)
        ..lineTo(p2.dx, p2.dy)
        ..close(),
      fill,
    );
  }

  @override
  bool shouldRepaint(covariant _ArrowPainter oldDelegate) => false;
}

class _StepBox extends StatelessWidget {
  const _StepBox({required this.step, required this.label});

  final TraceStep? step;
  final String label;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final s = step;
    final (Color accent, String trailing, String detail) = s == null
        ? (Colors.white24, '—', '')
        : switch (s.status) {
            TraceStepStatus.ok => (
                AvaTheme.ok,
                s.durationMs != null ? '${s.durationMs}ms' : '—',
                s.detail,
              ),
            TraceStepStatus.skipped => (
                AvaTheme.warn,
                l10n.traceStatusSkipped.toUpperCase(),
                s.detail,
              ),
            TraceStepStatus.disabled => (
                Colors.white38,
                l10n.traceStatusDisabled.toUpperCase(),
                s.detail,
              ),
            TraceStepStatus.error => (AvaTheme.danger, 'FAILED', s.detail),
          };

    return Container(
      width: _boxW,
      height: _boxH,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: _boxBg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: accent),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text(label,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                  color: Colors.white, fontWeight: FontWeight.w600, fontSize: 12.5)),
          if (detail.isNotEmpty) ...[
            const SizedBox(height: 3),
            Text(detail,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(color: Colors.white60, fontSize: 10)),
          ],
          const SizedBox(height: 4),
          Text(trailing,
              style: TextStyle(
                  color: accent, fontSize: 9.5, fontWeight: FontWeight.w700, letterSpacing: 0.5)),
        ],
      ),
    );
  }
}
