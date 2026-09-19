import 'package:flutter/material.dart';

import '../../l10n/app_localizations.dart';
import '../theme/ava_theme.dart';

class DialogSection {
  const DialogSection({
    required this.icon,
    required this.label,
    required this.builder,
  });

  final IconData icon;
  final String label;
  final WidgetBuilder builder;
}

// Layout constants shared by the rail and the painter: the tab behind the
// selected row is drawn from these, so they must agree.
const double _railWidth = 220;
const double _panelInset = 12;
const double _titleBlock = 64;
const double _rowHeight = 44;
const double _rowGap = 4;
const double _tabLeft = 12;
const double _panelRadius = 18;

double _rowTop(int i) => _titleBlock + i * (_rowHeight + _rowGap);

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
  double radius = _panelRadius,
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
  TabbedPanelPainter({required this.tabTop});

  final double tabTop;

  @override
  void paint(Canvas canvas, Size size) {
    final panel = Rect.fromLTRB(
      _railWidth,
      _panelInset,
      size.width - _panelInset,
      size.height - _panelInset,
    );
    final path = buildTabbedPanelPath(
      panel: panel,
      tabTop: tabTop,
      tabHeight: _rowHeight,
      tabLeft: _tabLeft,
    );

    canvas.drawPath(path, Paint()..color = AvaTheme.surface);

    canvas.save();
    canvas.clipPath(path);
    final glow = Rect.fromLTWH(panel.left, panel.top, panel.width, 2);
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
  bool shouldRepaint(TabbedPanelPainter old) => old.tabTop != tabTop;
}

/// Near-fullscreen modal: a left list of sections, a right panel showing the
/// selected section's screen. The selected row is joined to the panel by a
/// curved tab that slides between rows. Shared by Settings and Configuration.
class SectionedDialog extends StatefulWidget {
  SectionedDialog({super.key, required this.title, required this.sections})
    : assert(sections.isNotEmpty, 'SectionedDialog needs at least one section');

  final String title;
  final List<DialogSection> sections;

  @override
  State<SectionedDialog> createState() => _SectionedDialogState();
}

class _SectionedDialogState extends State<SectionedDialog> {
  int _selected = 0;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final section = widget.sections[_selected];

    return Dialog(
      insetPadding: const EdgeInsets.all(24),
      backgroundColor: AvaTheme.bg,
      surfaceTintColor: Colors.transparent,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          Positioned.fill(
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: _rowTop(_selected)),
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              builder: (_, top, _) =>
                  CustomPaint(painter: TabbedPanelPainter(tabTop: top)),
            ),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                width: _railWidth,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      height: _titleBlock,
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Padding(
                          padding: const EdgeInsets.only(left: 28),
                          child: Text(
                            widget.title,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                            ),
                          ),
                        ),
                      ),
                    ),
                    for (var i = 0; i < widget.sections.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(
                          left: _tabLeft,
                          bottom: _rowGap,
                        ),
                        child: SizedBox(
                          height: _rowHeight,
                          child: _SectionRow(
                            icon: widget.sections[i].icon,
                            label: widget.sections[i].label,
                            selected: i == _selected,
                            onTap: () => setState(() => _selected = i),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    0,
                    _panelInset,
                    _panelInset,
                    _panelInset,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(24, 14, 10, 6),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                section.label,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 16,
                                ),
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.close),
                              tooltip: l10n.traceClose,
                              onPressed: () => Navigator.pop(context),
                            ),
                          ],
                        ),
                      ),
                      Expanded(
                        child: ClipRRect(
                          borderRadius: const BorderRadius.vertical(
                            bottom: Radius.circular(_panelRadius),
                          ),
                          child: section.builder(context),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SectionRow extends StatelessWidget {
  const _SectionRow({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        mouseCursor: AvaTheme.clickable,
        borderRadius: BorderRadius.circular(10),
        hoverColor: selected ? Colors.transparent : AvaTheme.surface,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Row(
            children: [
              Icon(
                icon,
                size: 18,
                color: selected ? AvaTheme.accent : AvaTheme.textDim,
              ),
              const SizedBox(width: 12),
              Text(
                label,
                style: TextStyle(
                  color: selected ? null : AvaTheme.textDim,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
