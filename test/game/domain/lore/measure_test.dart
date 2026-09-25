import 'package:ava/game/data/lore/ingest/draft_rows.dart';
import 'package:ava/game/domain/lore/lore_attribute.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('MeasureValue', () {
    test('a stored row must hold exactly one of number/text', () {
      expect(() => MeasureValue.stored(1, 'one'), throwsArgumentError);
      expect(() => MeasureValue.stored(null, null), throwsArgumentError);
      expect(MeasureValue.stored(2, null), MeasureValue.number(2));
      expect(MeasureValue.stored(null, 'Rare'), MeasureValue.text('Rare'));
    });

    test('numbers must be finite, text non-empty', () {
      expect(() => MeasureValue.number(double.nan), throwsArgumentError);
      expect(() => MeasureValue.number(double.infinity), throwsArgumentError);
      expect(() => MeasureValue.text(''), throwsArgumentError);
    });

    test('prints whole numbers without ".0", fractions as-is', () {
      expect('${MeasureValue.number(200)}', '200');
      expect('${MeasureValue.number(50.0)}', '50');
      expect('${MeasureValue.number(545.6)}', '545.6');
      expect('${MeasureValue.number(-0.4)}', '-0.4');
      expect('${MeasureValue.number(161410900)}', '161,410,900');
      expect('${MeasureValue.number(1234.5)}', '1,234.5');
      expect('${MeasureValue.number(-4608)}', '-4,608');
    });
  });

  group('AttributeDraft', () {
    test('rejects a value of the wrong type for its measure', () {
      expect(
        () => AttributeDraft(
            entityKind: EntityKind.item, entityId: 'x', measure: Measure.rarity,
            value: MeasureValue.number(3)),
        throwsArgumentError,
      );
      expect(
        () => AttributeDraft(
            entityKind: EntityKind.item, entityId: 'x', measure: Measure.mass,
            value: MeasureValue.text('heavy')),
        throwsArgumentError,
      );
    });

    test('from raw JSON: absent or non-numeric is no attribute, not a zero', () {
      expect(AttributeDraft.number(EntityKind.item, 'x', Measure.mass, null), isNull);
      expect(AttributeDraft.number(EntityKind.item, 'x', Measure.mass, '200'), isNull);
      expect(AttributeDraft.number(EntityKind.item, 'x', Measure.mass, 200)!.value,
          MeasureValue.number(200));
      expect(AttributeDraft.text(EntityKind.item, 'x', Measure.rarity, ''), isNull);
    });
  });

  group('LoreAttribute.format', () {
    Map<Measure, MeasureValue> m(Map<Measure, num> values) =>
        {for (final e in values.entries) e.key: MeasureValue.number(e.value.toDouble())};

    test('single measures print with their unit', () {
      expect(LoreAttribute.mass.format(m({Measure.mass: 200})), '200 kg');
      expect(LoreAttribute.quantumSpeed.format(m({Measure.quantumSpeed: 161410900})),
          '161,410,900 m/s');
      expect(LoreAttribute.dps.format(m({Measure.dps: 545.6})), '545.6');
      expect(LoreAttribute.rarity.format({Measure.rarity: MeasureValue.text('Rare')}), 'Rare');
    });

    test('composites print only when every part is present', () {
      expect(LoreAttribute.speed.format(m({Measure.speedMax: 1193, Measure.speedScm: 226})),
          '1,193 m/s max, 226 cruise');
      expect(LoreAttribute.speed.format(m({Measure.speedMax: 1193})), isNull);
      expect(
          LoreAttribute.radarSignature.format(m({
            Measure.emissionIr: 8711,
            Measure.emissionEmIdle: 22078,
            Measure.emissionEmMax: 40520,
          })),
          'IR 8,711, EM 22,078-40,520');
    });

    test('crew reads as a range only when it is one; empty cargo is no fact', () {
      expect(LoreAttribute.crew.format(m({Measure.crewMin: 1, Measure.crewMax: 1})), '1');
      expect(LoreAttribute.crew.format(m({Measure.crewMin: 2, Measure.crewMax: 4})), '2-4');
      expect(LoreAttribute.cargo.format(m({Measure.cargoScu: 0})), isNull);
      expect(LoreAttribute.cargo.format(m({Measure.cargoScu: 4608})), '4,608 SCU');
    });

    test('scanner signal rounds to a whole number', () {
      expect(LoreAttribute.scannerSignal.format(m({Measure.scannerSignal: 4300.4})), '4,300');
    });

    test('identity/place attributes are never measure facts', () {
      for (final a in [LoreAttribute.size, LoreAttribute.manufacturer, LoreAttribute.loadout]) {
        expect(a.measures, isEmpty);
        expect(a.format(m({Measure.mass: 1})), isNull);
      }
    });
  });

  test('rankMeasure: one honest sort key, or none', () {
    expect(LoreAttribute.speed.rankMeasure, Measure.speedMax);
    expect(LoreAttribute.mass.rankMeasure, Measure.mass);
    expect(LoreAttribute.crew.rankMeasure, Measure.crewMax);
    expect(LoreAttribute.radarSignature.rankMeasure, isNull);
    expect(LoreAttribute.rarity.rankMeasure, isNull);
    expect(LoreAttribute.location.rankMeasure, isNull);
  });

  test('measureFacts keeps the requested order and skips what is missing', () {
    final facts = measureFacts({
      Measure.mass: MeasureValue.number(200),
      Measure.dps: MeasureValue.number(545.6),
    }, [LoreAttribute.dps, LoreAttribute.range, LoreAttribute.mass]);

    expect(facts.keys, ['dps', 'mass']);
  });

  group('LoreAttribute.formatRange (a group answer: "across 16 Hornets")', () {
    Map<Measure, MeasureValue> n(Map<Measure, num> m) =>
        {for (final e in m.entries) e.key: MeasureValue.number(e.value.toDouble())};
    final ghost = n({
      Measure.speedMax: 1150,
      Measure.speedScm: 220,
      Measure.emissionIr: 1693,
      Measure.emissionEmIdle: 6083,
      Measure.emissionEmMax: 11123,
      Measure.mass: 71059,
      Measure.crewMin: 1,
      Measure.crewMax: 1,
    });
    final heartseeker = n({
      Measure.speedMax: 1125,
      Measure.speedScm: 220,
      Measure.emissionIr: 8783,
      Measure.emissionEmIdle: 22280,
      Measure.emissionEmMax: 39818,
      Measure.mass: 80820,
      Measure.crewMin: 1,
      Measure.crewMax: 2,
    });
    final lo = measureExtremes([ghost, heartseeker], highest: false);
    final hi = measureExtremes([ghost, heartseeker], highest: true);

    test('measureExtremes takes each measure on its own', () {
      expect(lo[Measure.emissionIr], MeasureValue.number(1693));
      expect(hi[Measure.emissionEmMax], MeasureValue.number(39818));
      expect(measureExtremes([
        {Measure.rarity: MeasureValue.text('Rare')},
      ], highest: true), isEmpty, reason: 'text has no order');
    });

    test('composites span each part; equal ends print once', () {
      expect(LoreAttribute.speed.formatRange(lo, hi), '1,125-1,150 m/s max, 220 cruise');
      expect(LoreAttribute.radarSignature.formatRange(lo, hi), 'IR 1,693-8,783, EM 6,083-39,818');
      expect(LoreAttribute.crew.formatRange(lo, hi), '1-2');
      expect(LoreAttribute.mass.formatRange(lo, hi), '71,059-80,820 kg');
    });

    test('agility and quantum range, one ship and a spread', () {
      final a = n({
        Measure.agilityPitch: 52,
        Measure.agilityYaw: 43,
        Measure.agilityRoll: 148,
        Measure.quantumRange: 98749177090,
      });
      final b = n({
        Measure.agilityPitch: 68,
        Measure.agilityYaw: 52,
        Measure.agilityRoll: 200,
        Measure.quantumRange: 32223415682,
      });
      expect(LoreAttribute.agility.format(a), 'pitch 52, yaw 43, roll 148 °/s');
      expect(LoreAttribute.quantumRange.format(a), '98.7 Gm', reason: 'as the wiki prints it');
      final lo2 = measureExtremes([a, b], highest: false);
      final hi2 = measureExtremes([a, b], highest: true);
      expect(LoreAttribute.agility.formatRange(lo2, hi2), 'pitch 52-68, yaw 43-52, roll 148-200 °/s');
      expect(LoreAttribute.quantumRange.formatRange(lo2, hi2), '32.2-98.7 Gm');
    });

    test('no honest range: none', () {
      expect(LoreAttribute.radarCrossSection.formatRange(lo, hi), isNull);
      expect(LoreAttribute.rarity.formatRange(lo, hi), isNull);
      expect(LoreAttribute.loadout.formatRange(lo, hi), isNull);
      expect(LoreAttribute.dps.formatRange(lo, hi), isNull, reason: 'no DPS in the group');
    });
  });
}
