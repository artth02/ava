/// The figure in the middle of the Loadout tab's body layout: a standing
/// body split into head, torso, arms and legs, each tinted by how much of a
/// hit its armor takes off, with the backpack's straps when one is worn.
library;

import 'package:flutter/material.dart';

import '../../../domain/loadout/personal_loadout.dart';

/// The figure's own size; the layout places everything around it in these
/// coordinates.
const Size kBodyFigureSize = Size(220, 460);

const double _armWidth = 22;
const double _legWidth = 28;

final RRect _head = RRect.fromLTRBR(84, 8, 136, 72, const Radius.circular(24));

/// Shoulders, a chest narrowing to the waist, the neck.
final Path _torso = Path()
  ..moveTo(100, 70)
  ..lineTo(120, 70)
  ..lineTo(120, 86)
  ..lineTo(140, 86)
  ..quadraticBezierTo(158, 88, 158, 106)
  ..lineTo(148, 170)
  ..lineTo(142, 234)
  ..quadraticBezierTo(141, 242, 132, 242)
  ..lineTo(88, 242)
  ..quadraticBezierTo(79, 242, 78, 234)
  ..lineTo(72, 170)
  ..lineTo(62, 106)
  ..quadraticBezierTo(62, 88, 80, 86)
  ..lineTo(100, 86)
  ..close();

/// Shoulder, elbow, hand.
const _arms = [
  [Offset(56, 102), Offset(44, 174), Offset(40, 250)],
  [Offset(164, 102), Offset(176, 174), Offset(180, 250)],
];

/// Hip, knee, ankle.
const _legs = [
  [Offset(95, 250), Offset(93, 342), Offset(91, 428)],
  [Offset(125, 250), Offset(127, 342), Offset(129, 428)],
];

final _feet = [
  RRect.fromLTRBR(74, 426, 102, 446, const Radius.circular(8)),
  RRect.fromLTRBR(118, 426, 146, 446, const Radius.circular(8)),
];

/// Where each area's connector line ends (on its left edge, in figure
/// coordinates): the armor tiles sit to the figure's left.
const Map<BodyArea, Offset> kBodyAnchors = {
  BodyArea.head: Offset(84, 40),
  BodyArea.torso: Offset(70, 150),
  BodyArea.arms: Offset(31, 220),
  BodyArea.legs: Offset(79, 340),
};

double _distanceToSegment(Offset p, Offset a, Offset b) {
  final ab = b - a;
  final t = (((p - a).dx * ab.dx + (p - a).dy * ab.dy) / ab.distanceSquared).clamp(0.0, 1.0);
  return (p - (a + ab * t)).distance;
}

bool _onLimb(Offset p, List<Offset> joints, double width) {
  for (var i = 0; i + 1 < joints.length; i++) {
    if (_distanceToSegment(p, joints[i], joints[i + 1]) <= width / 2) return true;
  }
  return false;
}

/// The area under [p] (figure coordinates), null outside the figure.
BodyArea? bodyAreaAt(Offset p) {
  if (_head.contains(p)) return BodyArea.head;
  if (_arms.any((a) => _onLimb(p, a, _armWidth))) return BodyArea.arms;
  if (_legs.any((l) => _onLimb(p, l, _legWidth)) || _feet.any((f) => f.contains(p))) {
    return BodyArea.legs;
  }
  if (_torso.contains(p)) return BodyArea.torso;
  return null;
}

/// An area's fill for [damage] percent taken off a hit: [base] for nothing
/// protecting it, toward [accent] as protection grows (50% and up is full).
Color bodyAreaFill(double? damage, {required Color base, required Color accent}) {
  if (damage == null) return base;
  final t = (damage / 50).clamp(0.0, 1.0);
  return Color.lerp(base, accent, 0.18 + 0.62 * t)!;
}

class BodyFigurePainter extends CustomPainter {
  BodyFigurePainter({
    required this.protection,
    required this.backpack,
    required this.highlight,
    required this.base,
    required this.accent,
    required this.outline,
  });

  /// Damage taken off per area, percent; an area missing has nothing on it.
  final Map<BodyArea, double> protection;
  final bool backpack;

  /// Areas outlined in [accent] (the hovered tile's).
  final Set<BodyArea> highlight;
  final Color base;
  final Color accent;
  final Color outline;

  Color _fill(BodyArea a) => bodyAreaFill(protection[a], base: base, accent: accent);

  Paint _edge(BodyArea a) {
    final lit = highlight.contains(a);
    return Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = lit ? 2.2 : 1.2
      ..strokeJoin = StrokeJoin.round
      ..color = lit ? accent : outline;
  }

  /// A limb: its outline as a slightly wider stroke under its fill.
  void _limb(Canvas canvas, List<Offset> joints, double width, BodyArea area) {
    final path = Path()..moveTo(joints.first.dx, joints.first.dy);
    for (final j in joints.skip(1)) {
      path.lineTo(j.dx, j.dy);
    }
    final lit = highlight.contains(area);
    Paint stroke(double w, Color c) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = w
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = c;
    canvas.drawPath(path, stroke(width + (lit ? 4.4 : 2.4), lit ? accent : outline));
    canvas.drawPath(path, stroke(width, _fill(area)));
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / kBodyFigureSize.width);

    if (backpack) {
      // Peeking out behind the torso on both sides.
      final pack = RRect.fromLTRBR(62, 100, 158, 214, const Radius.circular(12));
      canvas.drawRRect(pack, Paint()..color = Color.lerp(base, outline, 0.45)!);
      canvas.drawRRect(
        pack,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = outline,
      );
    }
    for (final leg in _legs) {
      _limb(canvas, leg, _legWidth, BodyArea.legs);
    }
    for (final foot in _feet) {
      canvas.drawRRect(foot, Paint()..color = _fill(BodyArea.legs));
      canvas.drawRRect(foot, _edge(BodyArea.legs));
    }
    canvas.drawPath(_torso, Paint()..color = _fill(BodyArea.torso));
    canvas.drawPath(_torso, _edge(BodyArea.torso));
    for (final arm in _arms) {
      _limb(canvas, arm, _armWidth, BodyArea.arms);
    }
    canvas.drawRRect(_head, Paint()..color = _fill(BodyArea.head));
    canvas.drawRRect(_head, _edge(BodyArea.head));
    // The helmet's visor.
    canvas.drawRRect(
      RRect.fromLTRBR(93, 28, 127, 48, const Radius.circular(9)),
      Paint()..color = outline.withValues(alpha: 0.55),
    );
    if (backpack) {
      final strap = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round
        ..color = outline.withValues(alpha: 0.8);
      canvas.drawLine(const Offset(86, 88), const Offset(84, 206), strap);
      canvas.drawLine(const Offset(134, 88), const Offset(136, 206), strap);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(BodyFigurePainter old) =>
      old.backpack != backpack ||
      old.base != base ||
      old.accent != accent ||
      old.outline != outline ||
      !_sameMap(old.protection, protection) ||
      old.highlight.length != highlight.length ||
      !old.highlight.containsAll(highlight);

  static bool _sameMap(Map<BodyArea, double> a, Map<BodyArea, double> b) =>
      a.length == b.length && a.entries.every((e) => b[e.key] == e.value);
}
