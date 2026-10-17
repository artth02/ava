import 'package:ava/game/domain/loadout/personal_loadout.dart';
import 'package:ava/game/presentation/screens/loadout/body_figure.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('bodyAreaAt: each part of the figure, nothing outside it', () {
    expect(bodyAreaAt(const Offset(110, 40)), BodyArea.head);
    expect(bodyAreaAt(const Offset(110, 160)), BodyArea.torso);
    expect(bodyAreaAt(const Offset(110, 78)), BodyArea.torso, reason: 'the neck');
    expect(bodyAreaAt(const Offset(44, 174)), BodyArea.arms, reason: 'left elbow');
    expect(bodyAreaAt(const Offset(180, 245)), BodyArea.arms, reason: 'right hand');
    expect(bodyAreaAt(const Offset(93, 342)), BodyArea.legs, reason: 'left knee');
    expect(bodyAreaAt(const Offset(140, 436)), BodyArea.legs, reason: 'right foot');
    expect(bodyAreaAt(const Offset(10, 10)), isNull);
    expect(bodyAreaAt(const Offset(110, 300)), isNull, reason: 'between the legs');
  });

  test('every connector anchor is on the edge of its own part', () {
    for (final MapEntry(key: area, value: at) in kBodyAnchors.entries) {
      expect(bodyAreaAt(at + const Offset(3, 0)), area, reason: area.name);
    }
  });

  test('the tint grows with protection, from the base colour for nothing on', () {
    const base = Color(0xFF202530), accent = Color(0xFF2EC4B6);
    expect(bodyAreaFill(null, base: base, accent: accent), base);
    final light = bodyAreaFill(20, base: base, accent: accent);
    final heavy = bodyAreaFill(40, base: base, accent: accent);
    double distance(Color c) => (c.g - accent.g).abs() + (c.r - accent.r).abs() + (c.b - accent.b).abs();
    expect(distance(heavy), lessThan(distance(light)));
    expect(bodyAreaFill(90, base: base, accent: accent), bodyAreaFill(50, base: base, accent: accent),
        reason: '50% and up is full');
  });

  test('repaints when protection, the backpack or the highlight changes, not otherwise', () {
    BodyFigurePainter p({Map<BodyArea, double> protection = const {}, bool backpack = false, Set<BodyArea> lit = const {}}) =>
        BodyFigurePainter(
          protection: protection,
          backpack: backpack,
          highlight: lit,
          base: Colors.black,
          accent: Colors.teal,
          outline: Colors.grey,
        );
    expect(p().shouldRepaint(p()), isFalse);
    expect(p(protection: {BodyArea.torso: 40}).shouldRepaint(p()), isTrue);
    expect(p(backpack: true).shouldRepaint(p()), isTrue);
    expect(p(lit: {BodyArea.head}).shouldRepaint(p()), isTrue);
  });
}
