import 'package:flutter/material.dart';

import '../theme/ava_theme.dart';

/// What a hovered thing is, drawn in place over it: a [title] and a
/// [detail] line in a small card with an arrow pointing down at it. Shown
/// through an `OverlayPortal`, never a `Tooltip` (a tooltip in a list trips
/// the Windows accessibility bridge, see CLAUDE.md "Main page").
class HoverToast extends StatelessWidget {
  const HoverToast({super.key, required this.title, this.detail, required this.color});

  final String title;
  final String? detail;

  /// The border and the detail line.
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          constraints: const BoxConstraints(maxWidth: 280),
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          decoration: BoxDecoration(
            color: AvaTheme.bg,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: color.withValues(alpha: 0.4)),
            boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 22, offset: Offset(0, 8))],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                title,
                style: TextStyle(color: AvaTheme.text, fontSize: 11.5, fontWeight: FontWeight.w600),
              ),
              if (detail != null) ...[
                const SizedBox(height: 2),
                Text(detail!, style: TextStyle(color: color, fontSize: 11)),
              ],
            ],
          ),
        ),
        // The arrow, pointing down at what is hovered.
        CustomPaint(size: const Size(12, 6), painter: _ArrowPainter(color)),
      ],
    );
  }
}

class _ArrowPainter extends CustomPainter {
  _ArrowPainter(this.border);

  final Color border;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width / 2, size.height)
      ..lineTo(size.width, 0);
    canvas.drawPath(path, Paint()..color = AvaTheme.bg);
    canvas.drawPath(
      path,
      Paint()
        ..color = border.withValues(alpha: 0.4)
        ..style = PaintingStyle.stroke,
    );
  }

  @override
  bool shouldRepaint(covariant _ArrowPainter old) => old.border != border;
}

/// [child] with a [HoverToast] over it while the pointer is on it.
class HoverToastTarget extends StatefulWidget {
  const HoverToastTarget({super.key, required this.title, this.detail, required this.child});

  final String title;
  final String? detail;
  final Widget child;

  @override
  State<HoverToastTarget> createState() => _HoverToastTargetState();
}

class _HoverToastTargetState extends State<HoverToastTarget> {
  final _toast = OverlayPortalController();
  final _link = LayerLink();

  @override
  Widget build(BuildContext context) => MouseRegion(
        onEnter: (_) => setState(_toast.show),
        onExit: (_) => setState(_toast.hide),
        child: CompositedTransformTarget(
          link: _link,
          child: OverlayPortal(
            controller: _toast,
            overlayChildBuilder: (_) => Positioned(
              left: 0,
              top: 0,
              child: CompositedTransformFollower(
                link: _link,
                showWhenUnlinked: false,
                targetAnchor: Alignment.topCenter,
                followerAnchor: Alignment.bottomCenter,
                offset: const Offset(0, -4),
                child: IgnorePointer(
                  child: ExcludeSemantics(
                    child: HoverToast(title: widget.title, detail: widget.detail, color: AvaTheme.accent),
                  ),
                ),
              ),
            ),
            child: widget.child,
          ),
        ),
      );
}
