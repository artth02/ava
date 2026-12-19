import 'package:flutter/material.dart';

import '../theme/ava_theme.dart';

/// Corner radius of the content panel.
const double kPanelRadius = 18;

/// Gap between the panel and the window/dialog edge (top, right, bottom).
const double kPanelInset = 12;

/// Height of the accent line along the panel's top edge.
const double kPanelHighlight = 2;

/// The content panel's outline as one closed path: a rounded rectangle whose
/// left edge bulges out into a tab at [tabTop]..[tabTop] + [tabHeight], so the
/// selected rail row and the panel read as a single shape. The tab's outer
/// corners are rounded by [tabCorner]; where it meets the panel the edge
/// curves away in concave fillets of radius [fillet].
///
/// Requires `panel.top + radius + fillet <= tabTop` and the same below the
/// tab, so the fillets never run into the panel's own corners.
Path buildTabbedPanelPath({
  required Rect panel,
  required double tabTop,
  required double tabHeight,
  required double tabLeft,
  double radius = kPanelRadius,
  double fillet = 14,
  double tabCorner = 10,
}) {
  final l = panel.left, t = panel.top, r = panel.right, b = panel.bottom;
  final tabBottom = tabTop + tabHeight;
  assert(tabLeft + tabCorner <= l - fillet, 'tab is too narrow for its curves');
  assert(
    tabTop - fillet >= t + radius && tabBottom + fillet <= b - radius,
    'tab is too close to the panel corners',
  );

  // Clockwise around the outline; concave fillets turn the other way.
  return Path()
    ..moveTo(l + radius, t)
    ..lineTo(r - radius, t)
    ..arcToPoint(Offset(r, t + radius), radius: Radius.circular(radius))
    ..lineTo(r, b - radius)
    ..arcToPoint(Offset(r - radius, b), radius: Radius.circular(radius))
    ..lineTo(l + radius, b)
    ..arcToPoint(Offset(l, b - radius), radius: Radius.circular(radius))
    ..lineTo(l, tabBottom + fillet)
    ..arcToPoint(
      Offset(l - fillet, tabBottom),
      radius: Radius.circular(fillet),
      clockwise: false,
    )
    ..lineTo(tabLeft + tabCorner, tabBottom)
    ..arcToPoint(
      Offset(tabLeft, tabBottom - tabCorner),
      radius: Radius.circular(tabCorner),
    )
    ..lineTo(tabLeft, tabTop + tabCorner)
    ..arcToPoint(
      Offset(tabLeft + tabCorner, tabTop),
      radius: Radius.circular(tabCorner),
    )
    ..lineTo(l - fillet, tabTop)
    ..arcToPoint(
      Offset(l, tabTop - fillet),
      radius: Radius.circular(fillet),
      clockwise: false,
    )
    ..lineTo(l, t + radius)
    ..arcToPoint(Offset(l + radius, t), radius: Radius.circular(radius))
    ..close();
}

/// Paints the panel + tab from [buildTabbedPanelPath]: fill, hairline border
/// and a faint accent highlight along the top edge.
class TabbedPanelPainter extends CustomPainter {
  TabbedPanelPainter({
    required this.railWidth,
    required this.tabTop,
    required this.tabHeight,
    required this.tabLeft,
  });

  final double railWidth;
  final double tabTop;
  final double tabHeight;
  final double tabLeft;

  @override
  void paint(Canvas canvas, Size size) {
    final panel = Rect.fromLTRB(
      railWidth,
      kPanelInset,
      size.width - kPanelInset,
      size.height - kPanelInset,
    );
    final path = buildTabbedPanelPath(
      panel: panel,
      tabTop: tabTop,
      tabHeight: tabHeight,
      tabLeft: tabLeft,
    );

    canvas.drawPath(path, Paint()..color = AvaTheme.surface);

    canvas.save();
    canvas.clipPath(path);
    final glow = Rect.fromLTWH(panel.left, panel.top, panel.width, kPanelHighlight);
    canvas.drawRect(
      glow,
      Paint()
        ..shader = LinearGradient(
          colors: [
            AvaTheme.accent.withValues(alpha: 0),
            AvaTheme.accent.withValues(alpha: 0.5),
            AvaTheme.accent.withValues(alpha: 0),
          ],
        ).createShader(glow),
    );
    canvas.restore();

    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1
        ..color = AvaTheme.surfaceHi,
    );
  }

  @override
  bool shouldRepaint(TabbedPanelPainter old) =>
      old.railWidth != railWidth ||
      old.tabTop != tabTop ||
      old.tabHeight != tabHeight ||
      old.tabLeft != tabLeft;
}

/// A rail on the left and a rounded content [panel] on the right, joined by a
/// curved tab behind the selected rail row. Shared by the Settings/Configuration
/// dialogs and the main screen.
///
/// The tab is drawn from [tabTop]/[tabHeight], so the rail's rows must be laid
/// out at fixed heights that agree with them. [tabTop] animates when it
/// changes; [railWidth] is used as given, so a caller that animates the rail
/// width drives it from the same animation as the rail itself.
class TabbedPanel extends StatelessWidget {
  const TabbedPanel({
    super.key,
    required this.railWidth,
    required this.tabTop,
    required this.tabHeight,
    required this.rail,
    required this.panel,
    this.tabLeft = 12,
  });

  final double railWidth;
  final double tabTop;
  final double tabHeight;
  final double tabLeft;
  final Widget rail;
  final Widget panel;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: tabTop),
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            builder: (_, top, _) => CustomPaint(
              painter: TabbedPanelPainter(
                railWidth: railWidth,
                tabTop: top,
                tabHeight: tabHeight,
                tabLeft: tabLeft,
              ),
            ),
          ),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(width: railWidth, child: rail),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  0,
                  kPanelInset,
                  kPanelInset,
                  kPanelInset,
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(kPanelRadius),
                  child: panel,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
