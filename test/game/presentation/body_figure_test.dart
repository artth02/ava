import 'dart:io';
import 'dart:ui' as ui;

import 'package:ava/game/domain/loadout/personal_loadout.dart';
import 'package:ava/game/presentation/screens/loadout/body_figure.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('bodyAreaAt: each part of the drawing, nothing outside it', () {
    expect(bodyAreaAt(const Offset(136, 50)), BodyArea.head, reason: 'the visor');
    expect(bodyAreaAt(const Offset(136, 150)), BodyArea.torso, reason: 'the chest unit');
    expect(bodyAreaAt(const Offset(136, 270)), BodyArea.torso, reason: 'the belt');
    expect(bodyAreaAt(const Offset(40, 130)), BodyArea.arms, reason: 'the left shoulder');
    expect(bodyAreaAt(const Offset(30, 340)), BodyArea.arms, reason: 'the left glove');
    expect(bodyAreaAt(const Offset(240, 340)), BodyArea.arms, reason: 'the right glove');
    expect(bodyAreaAt(const Offset(85, 450)), BodyArea.legs, reason: 'the left knee');
    expect(bodyAreaAt(const Offset(200, 600)), BodyArea.legs, reason: 'the right boot');
    expect(bodyAreaAt(const Offset(5, 5)), isNull);
    expect(bodyAreaAt(const Offset(136, 500)), isNull, reason: 'between the legs');
  });

  testWidgets('the drawing in the bundle is the size the outlines are fitted to', (tester) async {
    await tester.runAsync(() async {
      final codec = await ui.instantiateImageCodec(File(kPilotFigureAsset).readAsBytesSync());
      final image = (await codec.getNextFrame()).image;
      expect(Size(image.width.toDouble(), image.height.toDouble()), kBodyFigureSize);
    });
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
          image: null,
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
